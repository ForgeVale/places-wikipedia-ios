import Foundation
import Testing

@testable import PlacesApp

@Suite("UIApplicationURLOpener")
struct UIApplicationURLOpenerTests {
    @Test("Forwards exact URL to open handler and returns true on success")
    func forwardsURLAndReturnsTrue() async throws {
        let expectedURL = try #require(URL(string: "wikipedia://places?lat=52.3547&lon=4.8339&name=Amsterdam"))
        let recorder = URLRecorder()
        let opener = UIApplicationURLOpener { url in
            await recorder.record(url)
            return true
        }

        let didOpen = await opener.open(expectedURL)
        let recorded = await recorder.urls

        #expect(didOpen)
        #expect(recorded == [expectedURL])
    }

    @Test("Returns false when open handler cannot open URL")
    func returnsFalseWhenOpenFails() async throws {
        let expectedURL = try #require(URL(string: "wikipedia://places?lat=40.4381&lon=-3.7496"))
        let opener = UIApplicationURLOpener { _ in false }

        let didOpen = await opener.open(expectedURL)

        #expect(!didOpen)
    }
}

private actor URLRecorder {
    private(set) var urls: [URL] = []

    func record(_ url: URL) {
        urls.append(url)
    }
}
