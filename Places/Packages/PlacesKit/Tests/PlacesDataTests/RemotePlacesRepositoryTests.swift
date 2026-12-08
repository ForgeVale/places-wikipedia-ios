import Foundation
import PlacesData
import PlacesDomain
import Testing

// MARK: - Test Doubles

private actor StubHTTPClient: HTTPClient {
    private let result: Result<(Data, URLResponse), any Error>
    private(set) var receivedRequests: [URLRequest] = []

    init(result: Result<(Data, URLResponse), any Error>) {
        self.result = result
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        receivedRequests.append(request)
        return try result.get()
    }
}

private struct UnexpectedTransportError: Error {}

private final class StubURLProtocol: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
        true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let handler = Self.handler else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }

        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

// MARK: - Helpers

private func makeHTTPResponse(
    url: URL,
    statusCode: Int = 200
) throws -> HTTPURLResponse {
    try #require(HTTPURLResponse(url: url, statusCode: statusCode, httpVersion: nil, headerFields: nil))
}

private func runInCancelledTask(_ operation: @escaping @Sendable () async -> Void) async {
    let (stream, continuation) = AsyncStream<Void>.makeStream()
    let task = Task {
        for await _ in stream {}
        await operation()
    }
    task.cancel()
    continuation.finish()
    await task.value
}

// MARK: - RemotePlacesRepository Tests

@Suite("RemotePlacesRepository")
struct RemotePlacesRepositoryTests {
    private func makeSampleURL() throws -> URL {
        try #require(URL(string: "https://example.com/locations.json"))
    }

    @Test("Decodes named and unnamed locations matching ABN AMRO payload shape")
    func decodesValidLocations() async throws {
        let sampleURL = try makeSampleURL()
        let json = """
            {
              "locations": [
                { "name": "Amsterdam", "lat": 52.3547498, "long": 4.8339215 },
                { "name": "  Mumbai  ", "lat": 19.0823998, "long": 72.8111468 },
                { "name": "Copenhagen", "lat": 55.6713442, "long": 12.523785 },
                { "name": "   ", "lat": 51.5074, "long": -0.1278 },
                { "lat": 40.4380638, "long": -3.7495758 }
              ]
            }
            """
        let client = StubHTTPClient(result: .success((Data(json.utf8), try makeHTTPResponse(url: sampleURL))))
        let repository = RemotePlacesRepository(client: client, endpointURL: sampleURL)

        let places = try await repository.fetchPlaces()

        let expected = [
            Place(
                name: "Amsterdam",
                coordinate: try Coordinate(latitude: 52.3547498, longitude: 4.8339215)
            ),
            Place(
                name: "Mumbai",
                coordinate: try Coordinate(latitude: 19.0823998, longitude: 72.8111468)
            ),
            Place(
                name: "Copenhagen",
                coordinate: try Coordinate(latitude: 55.6713442, longitude: 12.523785)
            ),
            Place(
                name: nil,
                coordinate: try Coordinate(latitude: 51.5074, longitude: -0.1278)
            ),
            Place(
                name: nil,
                coordinate: try Coordinate(latitude: 40.4380638, longitude: -3.7495758)
            ),
        ]
        #expect(places == expected)
    }

    @Test("Returns empty array when remote locations list is empty")
    func decodesEmptyLocations() async throws {
        let sampleURL = try makeSampleURL()
        let json = #"{"locations": []}"#
        let client = StubHTTPClient(result: .success((Data(json.utf8), try makeHTTPResponse(url: sampleURL))))
        let repository = RemotePlacesRepository(client: client, endpointURL: sampleURL)

        let places = try await repository.fetchPlaces()

        #expect(places.isEmpty)
    }

    @Test("Skips malformed or out-of-range entries while preserving valid locations")
    func skipsInvalidEntriesWithPartialFaultTolerance() async throws {
        let sampleURL = try makeSampleURL()
        let json = """
            {
              "locations": [
                { "name": "Missing Lat", "long": 4.8339215 },
                { "name": "Missing Long", "lat": 52.3547498 },
                { "name": "Out of Range Lat", "lat": 999.0, "long": 4.8339215 },
                { "name": "Out of Range Long", "lat": 52.3547498, "long": -200.0 },
                { "name": "Amsterdam", "lat": 52.3547498, "long": 4.8339215 }
              ]
            }
            """
        let client = StubHTTPClient(result: .success((Data(json.utf8), try makeHTTPResponse(url: sampleURL))))
        let repository = RemotePlacesRepository(client: client, endpointURL: sampleURL)

        let places = try await repository.fetchPlaces()

        #expect(places.count == 1)
        #expect(places.first?.name == "Amsterdam")
        #expect(places.first?.coordinate == (try Coordinate(latitude: 52.3547498, longitude: 4.8339215)))
    }

    @Test("Disambiguates duplicate remote entries into distinct Place IDs")
    func disambiguatesDuplicateEntries() async throws {
        let sampleURL = try makeSampleURL()
        let json = """
            {
              "locations": [
                { "name": "Amsterdam", "lat": 52.3547498, "long": 4.8339215 },
                { "name": "Amsterdam", "lat": 52.3547498, "long": 4.8339215 },
                { "name": "Amsterdam", "lat": 52.3547498, "long": 4.8339215 }
              ]
            }
            """
        let client = StubHTTPClient(result: .success((Data(json.utf8), try makeHTTPResponse(url: sampleURL))))
        let repository = RemotePlacesRepository(client: client, endpointURL: sampleURL)

        let places = try await repository.fetchPlaces()

        #expect(places.count == 3)
        #expect(Set(places.map(\.id)).count == 3)
        #expect(places[1].id == "\(places[0].id)#2")
        #expect(places[2].id == "\(places[0].id)#3")
    }

    @Test("Forwards configured endpoint URL, cache policy, and timeout interval in HTTP request")
    func forwardsEndpointURLAndTimeout() async throws {
        let sampleURL = try makeSampleURL()
        let json = #"{"locations": []}"#
        let client = StubHTTPClient(result: .success((Data(json.utf8), try makeHTTPResponse(url: sampleURL))))
        let repository = RemotePlacesRepository(client: client, endpointURL: sampleURL, timeoutInterval: 27)

        _ = try await repository.fetchPlaces()

        let requests = await client.receivedRequests
        #expect(requests.count == 1)
        #expect(requests.first?.url == sampleURL)
        #expect(requests.first?.cachePolicy == .reloadIgnoringLocalCacheData)
        #expect(requests.first?.timeoutInterval == 27)
    }

    @Test("Default endpoint points to ABN AMRO locations JSON")
    func defaultEndpointMatchesSpecification() {
        #expect(
            PlacesEndpoint.defaultLocationsURLString
                == "https://raw.githubusercontent.com/abnamrocoesd/assignment-ios/main/locations.json"
        )
        #expect(PlacesEndpoint.defaultLocationsURL?.absoluteString == PlacesEndpoint.defaultLocationsURLString)
    }

    @Test("Throws invalidResponse without calling HTTP client when endpoint URL is nil")
    func nilEndpointURLThrowsInvalidResponse() async throws {
        let sampleURL = try makeSampleURL()
        let client = StubHTTPClient(result: .success((Data(), try makeHTTPResponse(url: sampleURL))))
        let repository = RemotePlacesRepository(client: client, endpointURL: nil)

        await #expect(throws: PlacesLoadError.invalidResponse) {
            _ = try await repository.fetchPlaces()
        }
        #expect(await client.receivedRequests.isEmpty)
    }

    @Test("Throws invalidResponse when URLResponse is not an HTTPURLResponse")
    func nonHTTPResponseThrowsInvalidResponse() async throws {
        let sampleURL = try makeSampleURL()
        let nonHTTPResponse = URLResponse(
            url: sampleURL,
            mimeType: "application/json",
            expectedContentLength: 0,
            textEncodingName: nil
        )
        let client = StubHTTPClient(result: .success((Data(), nonHTTPResponse)))
        let repository = RemotePlacesRepository(client: client, endpointURL: sampleURL)

        await #expect(throws: PlacesLoadError.invalidResponse) {
            _ = try await repository.fetchPlaces()
        }
    }

    @Test(
        "Throws serverError for non-2xx HTTP status codes",
        arguments: [400, 404, 500, 503]
    )
    func nonSuccessStatusCodeThrowsServerError(statusCode: Int) async throws {
        let sampleURL = try makeSampleURL()
        let response = try makeHTTPResponse(url: sampleURL, statusCode: statusCode)
        let client = StubHTTPClient(result: .success((Data(), response)))
        let repository = RemotePlacesRepository(client: client, endpointURL: sampleURL)

        await #expect(throws: PlacesLoadError.serverError(statusCode: statusCode)) {
            _ = try await repository.fetchPlaces()
        }
    }

    @Test(
        "Throws decodingFailed for malformed JSON or missing locations key",
        arguments: [
            "not valid json",
            "{}",
            #"{"items": []}"#,
            #"{"locations": "invalid"}"#,
        ]
    )
    func malformedJSONThrowsDecodingFailed(rawJSON: String) async throws {
        let sampleURL = try makeSampleURL()
        let client = StubHTTPClient(result: .success((Data(rawJSON.utf8), try makeHTTPResponse(url: sampleURL))))
        let repository = RemotePlacesRepository(client: client, endpointURL: sampleURL)

        await #expect(throws: PlacesLoadError.decodingFailed) {
            _ = try await repository.fetchPlaces()
        }
    }

    @Test(
        "Maps connectivity and timeout URLErrors to networkUnavailable",
        arguments: [
            URLError.Code.notConnectedToInternet,
            .networkConnectionLost,
            .timedOut,
            .cannotFindHost,
            .cannotConnectToHost,
            .dnsLookupFailed,
            .dataNotAllowed,
            .internationalRoamingOff,
        ]
    )
    func networkURLErrorsMapToNetworkUnavailable(code: URLError.Code) async throws {
        let sampleURL = try makeSampleURL()
        let client = StubHTTPClient(result: .failure(URLError(code)))
        let repository = RemotePlacesRepository(client: client, endpointURL: sampleURL)

        await #expect(throws: PlacesLoadError.networkUnavailable) {
            _ = try await repository.fetchPlaces()
        }
    }

    @Test("Maps CancellationError to cancelled")
    func cancellationErrorMapsToCancelled() async throws {
        let sampleURL = try makeSampleURL()
        let client = StubHTTPClient(result: .failure(CancellationError()))
        let repository = RemotePlacesRepository(client: client, endpointURL: sampleURL)

        await #expect(throws: PlacesLoadError.cancelled) {
            _ = try await repository.fetchPlaces()
        }
    }

    @Test("Maps URLError.cancelled to cancelled")
    func urlErrorCancelledMapsToCancelled() async throws {
        let sampleURL = try makeSampleURL()
        let client = StubHTTPClient(result: .failure(URLError(.cancelled)))
        let repository = RemotePlacesRepository(client: client, endpointURL: sampleURL)

        await #expect(throws: PlacesLoadError.cancelled) {
            _ = try await repository.fetchPlaces()
        }
    }

    @Test("Throws cancelled immediately when calling Task is already cancelled")
    func preCancelledTaskThrowsCancelled() async throws {
        let sampleURL = try makeSampleURL()
        let client = StubHTTPClient(result: .success((Data(), try makeHTTPResponse(url: sampleURL))))
        let repository = RemotePlacesRepository(client: client, endpointURL: sampleURL)

        await runInCancelledTask {
            await #expect(throws: PlacesLoadError.cancelled) {
                _ = try await repository.fetchPlaces()
            }
        }

        #expect(await client.receivedRequests.isEmpty)
    }

    @Test("Maps unhandled URLError codes to unknown")
    func unhandledURLErrorMapsToUnknown() async throws {
        let sampleURL = try makeSampleURL()
        let client = StubHTTPClient(result: .failure(URLError(.badURL)))
        let repository = RemotePlacesRepository(client: client, endpointURL: sampleURL)

        await #expect(throws: PlacesLoadError.unknown) {
            _ = try await repository.fetchPlaces()
        }
    }

    @Test("Maps unexpected non-URL errors to unknown")
    func unexpectedErrorMapsToUnknown() async throws {
        let sampleURL = try makeSampleURL()
        let client = StubHTTPClient(result: .failure(UnexpectedTransportError()))
        let repository = RemotePlacesRepository(client: client, endpointURL: sampleURL)

        await #expect(throws: PlacesLoadError.unknown) {
            _ = try await repository.fetchPlaces()
        }
    }

    @Test("URLSessionHTTPClient executes requests via injected URLSession")
    func urlSessionHTTPClientExecutesOfflineRequest() async throws {
        let sampleURL = try makeSampleURL()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        let session = URLSession(configuration: configuration)
        defer {
            session.invalidateAndCancel()
            StubURLProtocol.handler = nil
        }

        let payload = Data(#"{"locations":[{"name":"Amsterdam","lat":52.3547498,"long":4.8339215}]}"#.utf8)
        let response = try makeHTTPResponse(url: sampleURL, statusCode: 200)
        StubURLProtocol.handler = { _ in
            (response, payload)
        }

        let client = URLSessionHTTPClient(session: session)
        let repository = RemotePlacesRepository(client: client, endpointURL: sampleURL)
        let places = try await repository.fetchPlaces()

        #expect(places.count == 1)
        #expect(places.first?.name == "Amsterdam")
    }
}
