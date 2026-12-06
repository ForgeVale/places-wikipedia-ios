import Foundation
import MapKit

/// Production ``LocationSearchExecuting`` adapter backed by `MKLocalSearch`.
///
/// Isolates non-`Sendable` MapKit objects on `@MainActor` and propagates Swift `Task`
/// cancellation directly to the underlying `MKLocalSearch`.
public struct MapKitLocationSearchExecutor: LocationSearchExecuting {
    public init() {}

    public func search(query: String) async throws -> [LocationSearchCandidate] {
        try Task.checkCancellation()

        let operation = MapKitSearchOperation(query: query)

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                Task { @MainActor in
                    operation.start(continuation: continuation)
                }
            }
        } onCancel: {
            Task { @MainActor in
                operation.cancel()
            }
        }
    }
}

@MainActor
private final class MapKitSearchOperation {
    private let query: String
    private var activeSearch: MKLocalSearch?
    private var continuation: CheckedContinuation<[LocationSearchCandidate], any Error>?
    private var isCancelled = false

    nonisolated init(query: String) {
        self.query = query
    }

    func start(continuation: CheckedContinuation<[LocationSearchCandidate], any Error>) {
        guard !isCancelled else {
            continuation.resume(throwing: CancellationError())
            return
        }

        self.continuation = continuation

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = query

        let search = MKLocalSearch(request: request)
        activeSearch = search

        search.start { [weak self] response, error in
            Task { @MainActor [weak self] in
                self?.handleCompletion(response: response, error: error)
            }
        }
    }

    func cancel() {
        isCancelled = true
        activeSearch?.cancel()
        activeSearch = nil

        if let pending = continuation {
            continuation = nil
            pending.resume(throwing: CancellationError())
        }
    }

    private func handleCompletion(response: MKLocalSearch.Response?, error: (any Error)?) {
        activeSearch = nil

        guard let pending = continuation else {
            return
        }
        continuation = nil

        if isCancelled {
            pending.resume(throwing: CancellationError())
            return
        }

        if let error {
            pending.resume(throwing: error)
            return
        }

        let candidates = (response?.mapItems ?? []).map(Self.makeCandidate(from:))
        pending.resume(returning: candidates)
    }

    private static func makeCandidate(from item: MKMapItem) -> LocationSearchCandidate {
        let placemark = item.placemark
        let coordinate = placemark.coordinate
        let subtitle = makeSubtitle(
            name: item.name,
            locality: placemark.locality,
            administrativeArea: placemark.administrativeArea,
            country: placemark.country,
            fallbackTitle: placemark.title
        )

        return LocationSearchCandidate(
            name: item.name,
            subtitle: subtitle,
            latitude: coordinate.latitude,
            longitude: coordinate.longitude
        )
    }

    private static func makeSubtitle(
        name: String?,
        locality: String?,
        administrativeArea: String?,
        country: String?,
        fallbackTitle: String?
    ) -> String? {
        let trimmedName = name?.trimmingCharacters(in: .whitespacesAndNewlines)

        var components: [String] = []
        for rawPart in [locality, administrativeArea, country] {
            guard let trimmed = rawPart?.trimmingCharacters(in: .whitespacesAndNewlines),
                !trimmed.isEmpty,
                trimmed != trimmedName,
                !components.contains(trimmed)
            else {
                continue
            }
            components.append(trimmed)
        }

        if !components.isEmpty {
            return components.joined(separator: ", ")
        }

        guard let fallback = fallbackTitle?.trimmingCharacters(in: .whitespacesAndNewlines),
            !fallback.isEmpty
        else {
            return nil
        }

        return fallback == trimmedName ? nil : fallback
    }
}
