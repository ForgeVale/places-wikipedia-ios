import Foundation
import PlacesDomain
import PlacesPresentation
import Testing

// MARK: - Test Doubles

private actor ScriptedSearchUseCase: SearchLocationsUseCaseProtocol {
    typealias Handler = @Sendable (String) async throws(LocationSearchError) -> [Place]

    private let handler: Handler
    private(set) var receivedQueries: [String] = []

    init(handler: @escaping Handler) {
        self.handler = handler
    }

    init(result: Result<[Place], LocationSearchError>) {
        self.handler = { _ throws(LocationSearchError) in
            try result.get()
        }
    }

    func execute(query: String) async throws(LocationSearchError) -> [Place] {
        receivedQueries.append(query)
        return try await handler(query)
    }
}

private actor QueryGate {
    private var pendingContinuation: CheckedContinuation<Void, Never>?
    private var startedContinuation: CheckedContinuation<Void, Never>?
    private var isStarted = false

    func waitForStart() async {
        if isStarted {
            return
        }
        await withCheckedContinuation { continuation in
            startedContinuation = continuation
        }
    }

    func suspend() async {
        await withCheckedContinuation { continuation in
            isStarted = true
            pendingContinuation = continuation
            startedContinuation?.resume()
            startedContinuation = nil
        }
    }

    func release() {
        pendingContinuation?.resume()
        pendingContinuation = nil
    }
}

private actor SearchSpyOpenPlaceUseCase: OpenPlaceUseCaseProtocol {
    private(set) var openedPlaces: [Place] = []
    private let errorToThrow: PlaceOpenError?
    private var gateContinuation: CheckedContinuation<Void, Never>?
    private var onStartContinuation: CheckedContinuation<Void, Never>?
    private var shouldSuspend = false

    init(errorToThrow: PlaceOpenError? = nil) {
        self.errorToThrow = errorToThrow
    }

    func suspendNextCall() {
        shouldSuspend = true
    }

    func waitUntilStarted() async {
        if gateContinuation != nil {
            return
        }
        await withCheckedContinuation { continuation in
            onStartContinuation = continuation
        }
    }

    func resumeSuspendedCall() {
        gateContinuation?.resume()
        gateContinuation = nil
    }

    func execute(place: Place) async throws(PlaceOpenError) {
        openedPlaces.append(place)
        if shouldSuspend {
            shouldSuspend = false
            await withCheckedContinuation { continuation in
                gateContinuation = continuation
                onStartContinuation?.resume()
                onStartContinuation = nil
            }
        }
        if let errorToThrow {
            throw errorToThrow
        }
    }
}

// MARK: - Suite

@Suite("LocationSearchViewModel")
@MainActor
struct LocationSearchViewModelTests {
    private let formatter = CoordinateFormatter(locale: Locale(identifier: "en_US_POSIX"))
    private let mapper = ErrorMessageMapper(locale: Locale(identifier: "en_US_POSIX"))

    private func makeViewModel(
        searchUseCase: any SearchLocationsUseCaseProtocol,
        openUseCase: any OpenPlaceUseCaseProtocol = SearchSpyOpenPlaceUseCase(),
        debounce: Duration = .zero
    ) -> LocationSearchViewModel {
        LocationSearchViewModel(
            searchLocationsUseCase: searchUseCase,
            openPlaceUseCase: openUseCase,
            coordinateFormatter: formatter,
            errorMapper: mapper,
            searchDebounceDuration: debounce
        )
    }

    @Test("Starts idle with empty query")
    func initialState() {
        let viewModel = makeViewModel(searchUseCase: ScriptedSearchUseCase(result: .success([])))

        #expect(viewModel.searchQuery == "")
        #expect(viewModel.searchState == .idle)
        #expect(viewModel.openingPlaceID == nil)
        #expect(viewModel.alert == nil)
        #expect(viewModel.pendingAnnouncement == nil)
    }

    @Test("submitSearch populates results and announces singular and plural counts")
    func submitSearchPopulatesResults() async throws {
        let onePlace = [
            Place(
                id: "rijks",
                name: "Rijksmuseum",
                subtitle: "Amsterdam, Netherlands",
                coordinate: try Coordinate(latitude: 52.3600, longitude: 4.8852)
            )
        ]
        let twoPlaces = [
            onePlace[0],
            Place(
                id: "dam",
                name: "Dam Square",
                subtitle: "Amsterdam, Netherlands",
                coordinate: try Coordinate(latitude: 52.3731, longitude: 4.8926)
            ),
        ]

        let singleVM = makeViewModel(
            searchUseCase: ScriptedSearchUseCase(result: .success(onePlace)),
            debounce: .seconds(10)
        )
        singleVM.updateSearchQuery("  Rijksmuseum  ")
        await singleVM.submitSearch()

        #expect(singleVM.searchState == .results(onePlace.map { PlaceViewData(place: $0, formatter: formatter) }))
        #expect(singleVM.pendingAnnouncement?.message == "Found 1 location.")

        let pluralVM = makeViewModel(
            searchUseCase: ScriptedSearchUseCase(result: .success(twoPlaces)),
            debounce: .seconds(10)
        )
        pluralVM.updateSearchQuery("Amsterdam")
        await pluralVM.submitSearch()

        #expect(pluralVM.searchState == .results(twoPlaces.map { PlaceViewData(place: $0, formatter: formatter) }))
        #expect(pluralVM.pendingAnnouncement?.message == "Found 2 locations.")
    }

    @Test("submitSearch transitions to noResults when search returns empty list")
    func submitSearchNoResults() async {
        let viewModel = makeViewModel(
            searchUseCase: ScriptedSearchUseCase(result: .success([])),
            debounce: .seconds(10)
        )
        viewModel.updateSearchQuery("Atlantis")

        await viewModel.submitSearch()

        #expect(viewModel.searchState == .noResults(query: "Atlantis"))
        #expect(viewModel.pendingAnnouncement?.message == "No locations found for Atlantis.")
    }

    @Test("Blank query resets state to idle without invoking search use case")
    func blankQueryDoesNotSearch() async {
        let spy = ScriptedSearchUseCase(result: .success([]))
        let viewModel = makeViewModel(searchUseCase: spy)

        viewModel.updateSearchQuery("   \n  ")
        await viewModel.submitSearch()

        #expect(viewModel.searchState == .idle)
        #expect(await spy.receivedQueries.isEmpty)
    }

    @Test("Search errors transition to failed and announce; cancelled and emptyQuery reset to idle")
    func searchErrorHandling() async {
        let failedVM = makeViewModel(
            searchUseCase: ScriptedSearchUseCase(result: .failure(.networkUnavailable)),
            debounce: .seconds(10)
        )
        failedVM.updateSearchQuery("Rotterdam")
        await failedVM.submitSearch()

        let expectedError = mapper.errorViewData(for: LocationSearchError.networkUnavailable)
        #expect(failedVM.searchState == .failed(expectedError))
        #expect(failedVM.pendingAnnouncement?.message == expectedError.accessibilityDescription)

        let cancelledVM = makeViewModel(
            searchUseCase: ScriptedSearchUseCase(result: .failure(.cancelled)),
            debounce: .seconds(10)
        )
        cancelledVM.updateSearchQuery("Utrecht")
        await cancelledVM.submitSearch()
        #expect(cancelledVM.searchState == .idle)
        #expect(cancelledVM.pendingAnnouncement == nil)

        let emptyQueryVM = makeViewModel(
            searchUseCase: ScriptedSearchUseCase(result: .failure(.emptyQuery)),
            debounce: .seconds(10)
        )
        emptyQueryVM.updateSearchQuery("Haarlem")
        await emptyQueryVM.submitSearch()
        #expect(emptyQueryVM.searchState == .idle)
    }

    @Test("updateSearchQuery debounces, short-circuits identical queries, and triggers search")
    func updateSearchQueryDebouncedExecution() async throws {
        let expectedPlace = Place(
            id: "delft",
            name: "Delft",
            coordinate: try Coordinate(latitude: 52.0116, longitude: 4.3571)
        )
        let completionGate = QueryGate()
        let searchUseCase = ScriptedSearchUseCase { _ in
            await completionGate.suspend()
            return [expectedPlace]
        }
        let viewModel = makeViewModel(searchUseCase: searchUseCase, debounce: .zero)

        viewModel.updateSearchQuery("Delft")
        // Updating with the exact same query should short-circuit without restarting search.
        viewModel.updateSearchQuery("Delft")

        await completionGate.waitForStart()
        #expect(viewModel.searchState == .searching)

        await completionGate.release()
        while viewModel.searchState == .searching {
            await Task.yield()
        }

        #expect(await searchUseCase.receivedQueries == ["Delft"])
        #expect(viewModel.searchState == .results([PlaceViewData(place: expectedPlace, formatter: formatter)]))
    }

    @Test("Slow earlier search response never overwrites newer query results")
    func staleResponseNeverOverwritesNewerQuery() async throws {
        let placeA = Place(
            id: "amsterdam",
            name: "Amsterdam",
            coordinate: try Coordinate(latitude: 52.3676, longitude: 4.9041)
        )
        let placeB = Place(
            id: "berlin",
            name: "Berlin",
            coordinate: try Coordinate(latitude: 52.5200, longitude: 13.4050)
        )

        let gateA = QueryGate()
        let searchUseCase = ScriptedSearchUseCase { query in
            if query == "Amsterdam" {
                await gateA.suspend()
                return [placeA]
            }
            return [placeB]
        }
        let viewModel = makeViewModel(searchUseCase: searchUseCase, debounce: .seconds(10))

        viewModel.updateSearchQuery("Amsterdam")
        let searchATask = Task { await viewModel.submitSearch() }
        await gateA.waitForStart()

        viewModel.updateSearchQuery("Berlin")
        await viewModel.submitSearch()

        #expect(viewModel.searchState == .results([PlaceViewData(place: placeB, formatter: formatter)]))

        // Release stale search A after B has already completed.
        await gateA.release()
        await searchATask.value

        #expect(viewModel.searchState == .results([PlaceViewData(place: placeB, formatter: formatter)]))
    }

    @Test("Slow earlier search failure never overwrites newer query results")
    func staleFailureNeverOverwritesNewerQuery() async throws {
        let placeB = Place(
            id: "berlin",
            name: "Berlin",
            coordinate: try Coordinate(latitude: 52.5200, longitude: 13.4050)
        )

        let gateA = QueryGate()
        let searchUseCase = ScriptedSearchUseCase { query throws(LocationSearchError) in
            if query == "Amsterdam" {
                await gateA.suspend()
                throw .networkUnavailable
            }
            return [placeB]
        }
        let viewModel = makeViewModel(searchUseCase: searchUseCase, debounce: .seconds(10))

        viewModel.updateSearchQuery("Amsterdam")
        let searchATask = Task { await viewModel.submitSearch() }
        await gateA.waitForStart()

        viewModel.updateSearchQuery("Berlin")
        await viewModel.submitSearch()

        await gateA.release()
        await searchATask.value

        #expect(viewModel.searchState == .results([PlaceViewData(place: placeB, formatter: formatter)]))
    }

    @Test("cancelPendingSearch and clearSearch cancel in-flight work cleanly")
    func cancelAndClearSearch() async throws {
        let gate = QueryGate()
        let place = Place(name: "Leiden", coordinate: try Coordinate(latitude: 52.1601, longitude: 4.4970))
        let searchUseCase = ScriptedSearchUseCase { _ in
            await gate.suspend()
            return [place]
        }

        // Cancel during debounce window before use case is ever invoked.
        let debouncedSpy = ScriptedSearchUseCase(result: .success([place]))
        let debouncedVM = makeViewModel(searchUseCase: debouncedSpy, debounce: .seconds(10))
        debouncedVM.updateSearchQuery("Leiden")
        debouncedVM.cancelPendingSearch()
        await Task.yield()
        #expect(await debouncedSpy.receivedQueries.isEmpty)

        // Cancel while actively searching resets state from .searching to .idle.
        let activeVM = makeViewModel(searchUseCase: searchUseCase, debounce: .seconds(10))
        activeVM.updateSearchQuery("Leiden")
        let searchTask = Task { await activeVM.submitSearch() }
        await gate.waitForStart()
        #expect(activeVM.searchState == .searching)

        activeVM.cancelPendingSearch()
        #expect(activeVM.searchState == .idle)

        await gate.release()
        await searchTask.value
        #expect(activeVM.searchState == .idle)

        // clearSearch wipes query and resets state.
        activeVM.clearSearch()
        #expect(activeVM.searchQuery == "")
        #expect(activeVM.searchState == .idle)
    }

    @Test("selectResult opens place, prevents concurrent double-tap, and handles errors")
    func selectResultAndErrorHandling() async throws {
        let place = Place(
            id: "amsterdam",
            name: "Amsterdam",
            coordinate: try Coordinate(latitude: 52.3676, longitude: 4.9041)
        )
        let item = PlaceViewData(place: place, formatter: formatter)

        let successSpy = SearchSpyOpenPlaceUseCase()
        await successSpy.suspendNextCall()
        let viewModel = makeViewModel(
            searchUseCase: ScriptedSearchUseCase(result: .success([place])),
            openUseCase: successSpy
        )

        let firstOpen = Task { await viewModel.selectResult(item) }
        await successSpy.waitUntilStarted()
        #expect(viewModel.openingPlaceID == item.id)

        let duplicateResult = await viewModel.selectResult(item)
        #expect(duplicateResult == false)

        await successSpy.resumeSuspendedCall()
        let firstResult = await firstOpen.value
        #expect(firstResult == true)
        #expect(viewModel.openingPlaceID == nil)
        #expect(await successSpy.openedPlaces == [place])

        // Error path + alert/announcement cleanup.
        let failingVM = makeViewModel(
            searchUseCase: ScriptedSearchUseCase(result: .success([place])),
            openUseCase: SearchSpyOpenPlaceUseCase(errorToThrow: .cannotOpenApplication),
            debounce: .seconds(10)
        )
        failingVM.updateSearchQuery("Amsterdam")
        await failingVM.submitSearch()
        #expect(failingVM.pendingAnnouncement != nil)
        failingVM.consumeAnnouncement()
        #expect(failingVM.pendingAnnouncement == nil)

        let failedOpen = await failingVM.selectResult(item)
        #expect(failedOpen == false)
        #expect(failingVM.alert == mapper.alert(for: .cannotOpenApplication, placeName: "Amsterdam"))

        failingVM.dismissAlert()
        #expect(failingVM.alert == nil)
    }

    @Test("Cancelling calling Task mid-flight resets searching state to idle on success or error")
    func externalTaskCancellationResetsSearchingState() async throws {
        let place = Place(name: "Groningen", coordinate: try Coordinate(latitude: 53.2194, longitude: 6.5665))

        let successGate = QueryGate()
        let successVM = makeViewModel(
            searchUseCase: ScriptedSearchUseCase { _ in
                await successGate.suspend()
                return [place]
            },
            debounce: .seconds(10)
        )
        successVM.updateSearchQuery("Groningen")
        let successTask = Task { await successVM.submitSearch() }
        await successGate.waitForStart()
        #expect(successVM.searchState == .searching)
        successTask.cancel()
        await successGate.release()
        await successTask.value
        #expect(successVM.searchState == .idle)

        let errorGate = QueryGate()
        let errorVM = makeViewModel(
            searchUseCase: ScriptedSearchUseCase { _ throws(LocationSearchError) in
                await errorGate.suspend()
                throw .networkUnavailable
            },
            debounce: .seconds(10)
        )
        errorVM.updateSearchQuery("Groningen")
        let errorTask = Task { await errorVM.submitSearch() }
        await errorGate.waitForStart()
        #expect(errorVM.searchState == .searching)
        errorTask.cancel()
        await errorGate.release()
        await errorTask.value
        #expect(errorVM.searchState == .idle)
    }
}
