import Foundation
import Observation
import PlacesDomain

/// Presentation state and debounced, cancellation-safe actions for searching locations by name or address.
@MainActor
@Observable
public final class LocationSearchViewModel {
    public private(set) var searchQuery: String = ""
    public private(set) var searchState: LocationSearchState = .idle
    public private(set) var openingPlaceID: String?
    public private(set) var alert: PresentationAlert?
    public private(set) var pendingAnnouncement: AccessibilityAnnouncement?

    private let searchLocationsUseCase: any SearchLocationsUseCaseProtocol
    private let openPlaceUseCase: any OpenPlaceUseCaseProtocol
    private let coordinateFormatter: CoordinateFormatter
    private let errorMapper: ErrorMessageMapper
    private let searchDebounceDuration: Duration

    private var activeSearchTask: Task<Void, Never>?
    private var searchGeneration: UInt64 = 0

    public init(
        searchLocationsUseCase: any SearchLocationsUseCaseProtocol,
        openPlaceUseCase: any OpenPlaceUseCaseProtocol,
        coordinateFormatter: CoordinateFormatter = CoordinateFormatter(),
        errorMapper: ErrorMessageMapper = ErrorMessageMapper(),
        searchDebounceDuration: Duration = .milliseconds(300)
    ) {
        self.searchLocationsUseCase = searchLocationsUseCase
        self.openPlaceUseCase = openPlaceUseCase
        self.coordinateFormatter = coordinateFormatter
        self.errorMapper = errorMapper
        self.searchDebounceDuration = searchDebounceDuration
    }

    /// Updates the query text and schedules a debounced search, cancelling any prior in-flight request.
    public func updateSearchQuery(_ newQuery: String) {
        guard searchQuery != newQuery else {
            return
        }

        searchQuery = newQuery
        activeSearchTask?.cancel()
        activeSearchTask = nil
        searchGeneration &+= 1

        let trimmed = newQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            searchState = .idle
            return
        }

        let generation = searchGeneration
        let debounceDuration = searchDebounceDuration
        activeSearchTask = Task { [weak self] in
            if debounceDuration > .zero {
                do {
                    try await Task.sleep(for: debounceDuration)
                } catch {
                    return
                }
            }

            guard !Task.isCancelled, let self, self.searchGeneration == generation else {
                return
            }

            await self.performSearch(query: trimmed, generation: generation)
        }
    }

    /// Executes the current query immediately without waiting for debounce (for Search/Return key or retry).
    public func submitSearch() async {
        activeSearchTask?.cancel()
        activeSearchTask = nil
        searchGeneration &+= 1

        let trimmed = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            searchState = .idle
            return
        }

        await performSearch(query: trimmed, generation: searchGeneration)
    }

    /// Cancels any pending search and resets query and results back to `.idle`.
    public func clearSearch() {
        activeSearchTask?.cancel()
        activeSearchTask = nil
        searchGeneration &+= 1
        searchQuery = ""
        searchState = .idle
    }

    /// Cancels any pending debounced or in-flight search (intended for view disappearance cleanup).
    public func cancelPendingSearch() {
        activeSearchTask?.cancel()
        activeSearchTask = nil
        searchGeneration &+= 1
        if searchState == .searching {
            searchState = .idle
        }
    }

    /// Opens the selected search result in Wikipedia, returning `true` on success and `false` on failure.
    @discardableResult
    public func selectResult(_ item: PlaceViewData) async -> Bool {
        guard openingPlaceID == nil else {
            return false
        }

        openingPlaceID = item.id
        defer { openingPlaceID = nil }

        do {
            try await openPlaceUseCase.execute(place: item.place)
            return true
        } catch {
            alert = errorMapper.alert(for: error, placeName: item.place.name)
            return false
        }
    }

    public func dismissAlert() {
        alert = nil
    }

    public func consumeAnnouncement() {
        pendingAnnouncement = nil
    }

    private func performSearch(query: String, generation: UInt64) async {
        searchState = .searching

        do {
            let places = try await searchLocationsUseCase.execute(query: query)
            guard !Task.isCancelled, generation == searchGeneration else {
                if generation == searchGeneration, searchState == .searching {
                    searchState = .idle
                }
                return
            }

            if places.isEmpty {
                searchState = .noResults(query: query)
                announce("No locations found for \(query).")
                return
            }

            let items = places.map { PlaceViewData(place: $0, formatter: coordinateFormatter) }
            searchState = .results(items)
            announce("Found \(items.count) \(items.count == 1 ? "location" : "locations").")
        } catch .cancelled {
            if generation == searchGeneration, searchState == .searching {
                searchState = .idle
            }
        } catch .emptyQuery {
            if generation == searchGeneration {
                searchState = .idle
            }
        } catch {
            guard !Task.isCancelled, generation == searchGeneration else {
                if generation == searchGeneration, searchState == .searching {
                    searchState = .idle
                }
                return
            }
            let errorViewData = errorMapper.errorViewData(for: error)
            searchState = .failed(errorViewData)
            announce(errorViewData.accessibilityDescription)
        }
    }

    private func announce(_ message: String) {
        pendingAnnouncement = AccessibilityAnnouncement(message: message)
    }
}
