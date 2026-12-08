import Foundation
import MapKit
import PlacesData
import PlacesDomain
import Testing

// MARK: - Test Doubles

private actor SpyLocationSearchExecutor: LocationSearchExecuting {
    private let result: Result<[LocationSearchCandidate], any Error>
    private(set) var receivedQueries: [String] = []

    init(result: Result<[LocationSearchCandidate], any Error>) {
        self.result = result
    }

    func search(query: String) async throws -> [LocationSearchCandidate] {
        receivedQueries.append(query)
        return try result.get()
    }
}

private struct UnexpectedSearchError: Error {}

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

// MARK: - MapKitLocationSearchService Tests

@Suite("MapKitLocationSearchService")
struct MapKitLocationSearchServiceTests {
    @Test("Trims query and maps valid candidates into Places")
    func trimsQueryAndMapsValidCandidates() async throws {
        let candidates = [
            LocationSearchCandidate(
                name: "Rijksmuseum",
                subtitle: "Amsterdam, Netherlands",
                latitude: 52.3600,
                longitude: 4.8852
            ),
            LocationSearchCandidate(
                name: nil,
                subtitle: "Dam Square, Amsterdam",
                latitude: 52.3731,
                longitude: 4.8926
            ),
        ]
        let spy = SpyLocationSearchExecutor(result: .success(candidates))
        let service = MapKitLocationSearchService(executor: spy)

        let results = try await service.search(query: "  Rijksmuseum \n")

        #expect(await spy.receivedQueries == ["Rijksmuseum"])
        let expected = [
            Place(
                name: "Rijksmuseum",
                subtitle: "Amsterdam, Netherlands",
                coordinate: try Coordinate(latitude: 52.3600, longitude: 4.8852)
            ),
            Place(
                name: nil,
                subtitle: "Dam Square, Amsterdam",
                coordinate: try Coordinate(latitude: 52.3731, longitude: 4.8926)
            ),
        ]
        #expect(results == expected)
    }

    @Test(
        "Throws emptyQuery without calling executor for blank queries",
        arguments: ["", "   ", "\t\n"]
    )
    func rejectsBlankQueriesWithoutCallingExecutor(query: String) async {
        let spy = SpyLocationSearchExecutor(result: .success([]))
        let service = MapKitLocationSearchService(executor: spy)

        await #expect(throws: LocationSearchError.emptyQuery) {
            _ = try await service.search(query: query)
        }
        #expect(await spy.receivedQueries.isEmpty)
    }

    @Test("Skips candidates with invalid coordinates while preserving valid matches")
    func skipsInvalidCoordinates() async throws {
        let candidates = [
            LocationSearchCandidate(name: "Bad Lat", subtitle: nil, latitude: 95, longitude: 4.9),
            LocationSearchCandidate(name: "Bad Lon", subtitle: nil, latitude: 52.3, longitude: -181),
            LocationSearchCandidate(name: "NaN", subtitle: nil, latitude: .nan, longitude: 0),
            LocationSearchCandidate(
                name: "Amsterdam Centraal",
                subtitle: "Amsterdam, Netherlands",
                latitude: 52.3791,
                longitude: 4.9003
            ),
        ]
        let spy = SpyLocationSearchExecutor(result: .success(candidates))
        let service = MapKitLocationSearchService(executor: spy)

        let results = try await service.search(query: "Amsterdam Centraal")

        #expect(results.count == 1)
        #expect(results.first?.name == "Amsterdam Centraal")
        #expect(results.first?.subtitle == "Amsterdam, Netherlands")
    }

    @Test("Disambiguates duplicate candidates into distinct Place IDs")
    func disambiguatesDuplicateCandidates() async throws {
        let duplicate = LocationSearchCandidate(
            name: "Dam Square",
            subtitle: "Amsterdam, Netherlands",
            latitude: 52.3731,
            longitude: 4.8926
        )
        let spy = SpyLocationSearchExecutor(result: .success([duplicate, duplicate]))
        let service = MapKitLocationSearchService(executor: spy)

        let results = try await service.search(query: "Dam Square")

        #expect(results.count == 2)
        #expect(Set(results.map(\.id)).count == 2)
        #expect(results[1].id == "\(results[0].id)#2")
    }

    @Test("Maps MKError.placemarkNotFound to empty array rather than an error")
    func placemarkNotFoundReturnsEmptyArray() async throws {
        let spy = SpyLocationSearchExecutor(result: .failure(MKError(.placemarkNotFound)))
        let service = MapKitLocationSearchService(executor: spy)

        let results = try await service.search(query: "NoSuchPlaceXYZ")

        #expect(results.isEmpty)
    }

    @Test("Maps CancellationError and URLError.cancelled to cancelled")
    func mapsCancellationErrors() async {
        let cancellationService = MapKitLocationSearchService(
            executor: SpyLocationSearchExecutor(result: .failure(CancellationError()))
        )
        await #expect(throws: LocationSearchError.cancelled) {
            _ = try await cancellationService.search(query: "Amsterdam")
        }

        let urlCancelledService = MapKitLocationSearchService(
            executor: SpyLocationSearchExecutor(result: .failure(URLError(.cancelled)))
        )
        await #expect(throws: LocationSearchError.cancelled) {
            _ = try await urlCancelledService.search(query: "Amsterdam")
        }
    }

    @Test("Throws cancelled immediately when calling Task is already cancelled")
    func preCancelledTaskThrowsCancelled() async {
        let spy = SpyLocationSearchExecutor(result: .success([]))
        let service = MapKitLocationSearchService(executor: spy)

        await runInCancelledTask {
            await #expect(throws: LocationSearchError.cancelled) {
                _ = try await service.search(query: "Amsterdam")
            }
        }

        #expect(await spy.receivedQueries.isEmpty)
    }

    @Test("Maps URLError and MapKit server/throttling errors to networkUnavailable")
    func mapsNetworkErrorsToNetworkUnavailable() async {
        let errors: [any Error] = [
            URLError(.notConnectedToInternet),
            URLError(.timedOut),
            MKError(.serverFailure),
            MKError(.loadingThrottled),
        ]

        for error in errors {
            let service = MapKitLocationSearchService(
                executor: SpyLocationSearchExecutor(result: .failure(error))
            )
            await #expect(throws: LocationSearchError.networkUnavailable) {
                _ = try await service.search(query: "Amsterdam")
            }
        }
    }

    @Test("Maps MKError wrapping underlying URLError to networkUnavailable or cancelled")
    func mapsMKErrorWithUnderlyingURLError() async {
        let offlineMKError = MKError(
            .unknown,
            userInfo: [NSUnderlyingErrorKey: URLError(.notConnectedToInternet)]
        )
        let offlineService = MapKitLocationSearchService(
            executor: SpyLocationSearchExecutor(result: .failure(offlineMKError))
        )
        await #expect(throws: LocationSearchError.networkUnavailable) {
            _ = try await offlineService.search(query: "Amsterdam")
        }

        let cancelledMKError = MKError(
            .unknown,
            userInfo: [NSUnderlyingErrorKey: URLError(.cancelled)]
        )
        let cancelledService = MapKitLocationSearchService(
            executor: SpyLocationSearchExecutor(result: .failure(cancelledMKError))
        )
        await #expect(throws: LocationSearchError.cancelled) {
            _ = try await cancelledService.search(query: "Amsterdam")
        }
    }

    @Test("Maps other MapKit and arbitrary errors to searchFailed")
    func mapsOtherErrorsToSearchFailed() async {
        let errors: [any Error] = [
            MKError(.unknown),
            MKError(.directionsNotFound),
            UnexpectedSearchError(),
        ]

        for error in errors {
            let service = MapKitLocationSearchService(
                executor: SpyLocationSearchExecutor(result: .failure(error))
            )
            await #expect(throws: LocationSearchError.searchFailed) {
                _ = try await service.search(query: "Amsterdam")
            }
        }
    }

    @Test("Default initializer uses MapKitLocationSearchExecutor and respects pre-cancelled Task")
    func defaultExecutorRespectsPreCancelledTask() async {
        let service = MapKitLocationSearchService()

        await runInCancelledTask {
            await #expect(throws: LocationSearchError.cancelled) {
                _ = try await service.search(query: "Amsterdam")
            }
        }
    }

    @Test("MapKitLocationSearchExecutor throws CancellationError when Task is already cancelled")
    func mapKitExecutorRespectsPreCancelledTask() async {
        let executor = MapKitLocationSearchExecutor()

        await runInCancelledTask {
            await #expect(throws: CancellationError.self) {
                _ = try await executor.search(query: "Amsterdam")
            }
        }
    }
}
