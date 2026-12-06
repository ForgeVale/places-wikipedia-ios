import Foundation
import PlacesData
import PlacesDomain
import PlacesPresentation
import Testing

@testable import PlacesApp

@MainActor
@Suite("AppContainer")
struct AppContainerTests {
    @Test("Wires PlacesRepository into PlacesListViewModel and maps loaded items")
    func wiresPlacesListLoading() async throws {
        let amsterdam = Place(
            name: "Amsterdam",
            coordinate: try Coordinate(latitude: 52.3547498, longitude: 4.8339215)
        )
        let container = makeContainer(placesResult: .success([amsterdam]))

        await container.placesListViewModel.loadPlaces()

        guard case .loaded(let items) = container.placesListViewModel.state else {
            Issue.record("Expected loaded state, got \(container.placesListViewModel.state)")
            return
        }
        #expect(items.count == 1)
        #expect(items.first?.title == "Amsterdam")
        #expect(items.first?.formattedCoordinates == "52.3547° N, 4.8339° E")
    }

    @Test("Wires PlacesListViewModel open action through WikipediaDeepLinkBuilder to URLOpening")
    func wiresPlacesListOpening() async throws {
        let madrid = Place(
            name: nil,
            coordinate: try Coordinate(latitude: 40.4380638, longitude: -3.7495758)
        )
        let opener = SpyURLOpener(shouldOpen: true)
        let container = makeContainer(placesResult: .success([madrid]), urlOpener: opener)

        await container.placesListViewModel.loadPlaces()
        guard case .loaded(let items) = container.placesListViewModel.state, let item = items.first else {
            Issue.record("Expected loaded place item")
            return
        }

        await container.placesListViewModel.open(item)

        let openedURLs = await opener.openedURLs
        #expect(openedURLs.count == 1)
        #expect(openedURLs.first?.absoluteString == "wikipedia://places?lat=40.4380638&lon=-3.7495758")
        #expect(container.placesListViewModel.alert == nil)
    }

    @Test("Surfaces alert when URLOpening cannot open Wikipedia")
    func surfacesAlertWhenWikipediaUnavailable() async throws {
        let amsterdam = Place(
            name: "Amsterdam",
            coordinate: try Coordinate(latitude: 52.3547498, longitude: 4.8339215)
        )
        let opener = SpyURLOpener(shouldOpen: false)
        let container = makeContainer(placesResult: .success([amsterdam]), urlOpener: opener)

        await container.placesListViewModel.loadPlaces()
        guard case .loaded(let items) = container.placesListViewModel.state, let item = items.first else {
            Issue.record("Expected loaded place item")
            return
        }

        await container.placesListViewModel.open(item)

        #expect(container.placesListViewModel.alert?.title == "Wikipedia Not Available")
    }

    @Test("Wires LocationSearching into LocationSearchViewModel and opens selected result")
    func wiresLocationSearchAndSelection() async throws {
        let museum = Place(
            name: "Rijksmuseum",
            subtitle: "Amsterdam, Netherlands",
            coordinate: try Coordinate(latitude: 52.36, longitude: 4.8852)
        )
        let opener = SpyURLOpener(shouldOpen: true)
        let container = makeContainer(searchResult: .success([museum]), urlOpener: opener)

        container.locationSearchViewModel.updateSearchQuery("Rijksmuseum")
        await container.locationSearchViewModel.submitSearch()

        guard case .results(let items) = container.locationSearchViewModel.searchState, let item = items.first else {
            Issue.record("Expected search results")
            return
        }

        let didOpen = await container.locationSearchViewModel.selectResult(item)
        let openedURLs = await opener.openedURLs

        #expect(didOpen)
        #expect(openedURLs.first?.absoluteString == "wikipedia://places?lat=52.36&lon=4.8852&name=Rijksmuseum")
    }

    @Test("Wires CustomCoordinatesViewModel validation and URL opening")
    func wiresCustomCoordinatesSubmission() async {
        let opener = SpyURLOpener(shouldOpen: true)
        let container = makeContainer(urlOpener: opener)

        container.customCoordinatesViewModel.customName = "Custom Spot"
        container.customCoordinatesViewModel.latitudeInput = "52,3547"
        container.customCoordinatesViewModel.longitudeInput = "4,8339"

        let didOpen = await container.customCoordinatesViewModel.submit()
        let openedURLs = await opener.openedURLs

        #expect(didOpen)
        #expect(openedURLs.first?.absoluteString == "wikipedia://places?lat=52.3547&lon=4.8339&name=Custom%20Spot")
    }

    private func makeContainer(
        placesResult: Result<[Place], PlacesLoadError> = .success([]),
        searchResult: Result<[Place], LocationSearchError> = .success([]),
        urlOpener: any URLOpening = SpyURLOpener(shouldOpen: true)
    ) -> AppContainer {
        let posixLocale = Locale(identifier: "en_US_POSIX")
        return AppContainer(
            placesRepository: StubPlacesRepository(result: placesResult),
            locationSearchService: StubLocationSearchService(result: searchResult),
            urlOpener: urlOpener,
            coordinateFormatter: CoordinateFormatter(locale: posixLocale),
            errorMapper: ErrorMessageMapper(locale: posixLocale),
            searchDebounceDuration: .zero
        )
    }
}

private struct StubPlacesRepository: PlacesRepository {
    let result: Result<[Place], PlacesLoadError>

    func fetchPlaces() async throws(PlacesLoadError) -> [Place] {
        try result.get()
    }
}

private struct StubLocationSearchService: LocationSearching {
    let result: Result<[Place], LocationSearchError>

    func search(query: String) async throws(LocationSearchError) -> [Place] {
        try result.get()
    }
}

private actor SpyURLOpener: URLOpening {
    private let shouldOpen: Bool
    private(set) var openedURLs: [URL] = []

    init(shouldOpen: Bool) {
        self.shouldOpen = shouldOpen
    }

    func open(_ url: URL) async -> Bool {
        openedURLs.append(url)
        return shouldOpen
    }
}
