import Foundation
import MapKit
import PlacesDomain

/// Searches geographic places by name or street address using an injected ``LocationSearchExecuting`` adapter.
public struct MapKitLocationSearchService: LocationSearching {
    private let executor: any LocationSearchExecuting

    public init(executor: any LocationSearchExecuting = MapKitLocationSearchExecutor()) {
        self.executor = executor
    }

    public func search(query: String) async throws(LocationSearchError) -> [Place] {
        if Task.isCancelled {
            throw .cancelled
        }

        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedQuery.isEmpty else {
            throw .emptyQuery
        }

        let candidates = try await executeSearch(query: trimmedQuery)
        return mapPlaces(from: candidates)
    }

    private func executeSearch(query: String) async throws(LocationSearchError) -> [LocationSearchCandidate] {
        do {
            return try await executor.search(query: query)
        } catch is CancellationError {
            throw .cancelled
        } catch let urlError as URLError {
            throw urlError.code == .cancelled ? .cancelled : .networkUnavailable
        } catch let mkError as MKError {
            switch mkError.code {
            case .placemarkNotFound:
                return []
            case .serverFailure, .loadingThrottled:
                throw .networkUnavailable
            default:
                if let underlyingURLError = (mkError as NSError).userInfo[NSUnderlyingErrorKey] as? URLError {
                    throw underlyingURLError.code == .cancelled ? .cancelled : .networkUnavailable
                }
                throw .searchFailed
            }
        } catch {
            throw .searchFailed
        }
    }

    private func mapPlaces(from candidates: [LocationSearchCandidate]) -> [Place] {
        let validPlaces = candidates.compactMap { candidate -> Place? in
            guard
                let coordinate = try? Coordinate(
                    latitude: candidate.latitude,
                    longitude: candidate.longitude
                )
            else {
                return nil
            }
            return Place(
                name: candidate.name,
                subtitle: candidate.subtitle,
                coordinate: coordinate
            )
        }

        return PlaceIDDisambiguator.disambiguate(validPlaces)
    }
}
