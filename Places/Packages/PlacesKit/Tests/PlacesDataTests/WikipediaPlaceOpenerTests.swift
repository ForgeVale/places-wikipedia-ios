import Foundation
import PlacesData
import PlacesDomain
import Testing

// MARK: - Test Doubles

private struct StubDeepLinkBuilder: WikipediaDeepLinkBuilding {
    let url: URL?

    func makeURL(for place: Place) -> URL? {
        url
    }
}

private actor SpyURLOpener: URLOpening {
    private let shouldSucceed: Bool
    private(set) var openedURLs: [URL] = []

    init(shouldSucceed: Bool) {
        self.shouldSucceed = shouldSucceed
    }

    func open(_ url: URL) async -> Bool {
        openedURLs.append(url)
        return shouldSucceed
    }
}

// MARK: - WikipediaPlaceOpener Tests

@Suite("WikipediaPlaceOpener")
struct WikipediaPlaceOpenerTests {
    @Test("Builds Wikipedia URL and forwards it to URLOpening")
    func opensBuiltURLSuccessfully() async throws {
        let spy = SpyURLOpener(shouldSucceed: true)
        let opener = WikipediaPlaceOpener(urlOpener: spy)
        let place = Place(
            name: "Amsterdam",
            coordinate: try Coordinate(latitude: 52.3547498, longitude: 4.8339215)
        )

        try await opener.open(place)

        let openedURLs = await spy.openedURLs
        #expect(openedURLs.map(\.absoluteString) == ["wikipedia://places?lat=52.3547498&lon=4.8339215&name=Amsterdam"])
    }

    @Test("Throws cannotOpenApplication when URLOpening returns false")
    func throwsCannotOpenApplicationWhenOpenerFails() async throws {
        let spy = SpyURLOpener(shouldSucceed: false)
        let opener = WikipediaPlaceOpener(urlOpener: spy)
        let place = Place(
            name: "Mumbai",
            coordinate: try Coordinate(latitude: 19.0823998, longitude: 72.8111468)
        )

        await #expect(throws: PlaceOpenError.cannotOpenApplication) {
            try await opener.open(place)
        }
        #expect(await spy.openedURLs.count == 1)
    }

    @Test("Throws invalidURL without calling URLOpening when builder returns nil")
    func throwsInvalidURLWhenBuilderReturnsNil() async throws {
        let spy = SpyURLOpener(shouldSucceed: true)
        let opener = WikipediaPlaceOpener(urlBuilder: StubDeepLinkBuilder(url: nil), urlOpener: spy)
        let place = Place(
            name: "Copenhagen",
            coordinate: try Coordinate(latitude: 55.6713442, longitude: 12.523785)
        )

        await #expect(throws: PlaceOpenError.invalidURL) {
            try await opener.open(place)
        }
        #expect(await spy.openedURLs.isEmpty)
    }
}
