import Observation
import PlacesDomain

/// Presentation state and actions for loading, refreshing, and opening fetched places.
@MainActor
@Observable
public final class PlacesListViewModel {
    public private(set) var state: PlacesListState = .idle
    public private(set) var isRefreshing: Bool = false
    public private(set) var openingPlaceID: String?
    public private(set) var alert: PresentationAlert?
    public private(set) var pendingAnnouncement: AccessibilityAnnouncement?

    private let fetchPlacesUseCase: any FetchPlacesUseCaseProtocol
    private let openPlaceUseCase: any OpenPlaceUseCaseProtocol
    private let coordinateFormatter: CoordinateFormatter
    private let errorMapper: ErrorMessageMapper
    private var loadGeneration: UInt64 = 0

    public init(
        fetchPlacesUseCase: any FetchPlacesUseCaseProtocol,
        openPlaceUseCase: any OpenPlaceUseCaseProtocol,
        coordinateFormatter: CoordinateFormatter = CoordinateFormatter(),
        errorMapper: ErrorMessageMapper = ErrorMessageMapper()
    ) {
        self.fetchPlacesUseCase = fetchPlacesUseCase
        self.openPlaceUseCase = openPlaceUseCase
        self.coordinateFormatter = coordinateFormatter
        self.errorMapper = errorMapper
    }

    /// Loads places only when the state is `.idle`, avoiding redundant fetches across view reappearances.
    public func loadIfNeeded() async {
        guard state == .idle else {
            return
        }
        await loadPlaces()
    }

    /// Performs a full load transition (`.loading` → `.loaded` / `.empty` / `.failed`).
    public func loadPlaces() async {
        guard state != .loading, !isRefreshing else {
            return
        }

        let previousState = state
        loadGeneration &+= 1
        let generation = loadGeneration
        state = .loading

        do {
            let places = try await fetchPlacesUseCase.execute()
            guard !Task.isCancelled, generation == loadGeneration else {
                if state == .loading {
                    state = previousState
                }
                return
            }
            applyLoadedPlaces(places)
        } catch .cancelled {
            if generation == loadGeneration {
                state = previousState
            }
        } catch {
            guard !Task.isCancelled, generation == loadGeneration else {
                if state == .loading {
                    state = previousState
                }
                return
            }
            let errorViewData = errorMapper.errorViewData(for: error)
            state = .failed(errorViewData)
            announce(errorViewData.accessibilityDescription)
        }
    }

    /// Refreshes places while preserving existing `.loaded` items on screen and surfacing errors via an alert.
    public func refresh() async {
        guard !isRefreshing, state != .loading else {
            return
        }

        let hadLoadedContent: Bool =
            if case .loaded = state {
                true
            } else {
                false
            }

        loadGeneration &+= 1
        let generation = loadGeneration
        isRefreshing = true
        defer {
            if generation == loadGeneration {
                isRefreshing = false
            }
        }

        do {
            let places = try await fetchPlacesUseCase.execute()
            guard !Task.isCancelled, generation == loadGeneration else {
                return
            }
            applyLoadedPlaces(places)
        } catch .cancelled {
            return
        } catch {
            guard !Task.isCancelled, generation == loadGeneration else {
                return
            }
            if hadLoadedContent {
                alert = errorMapper.alert(for: error)
            } else {
                let errorViewData = errorMapper.errorViewData(for: error)
                state = .failed(errorViewData)
                announce(errorViewData.accessibilityDescription)
            }
        }
    }

    /// Opens the selected place in Wikipedia while preventing concurrent duplicate launches.
    public func open(_ item: PlaceViewData) async {
        guard openingPlaceID == nil else {
            return
        }

        openingPlaceID = item.id
        defer { openingPlaceID = nil }

        do {
            try await openPlaceUseCase.execute(place: item.place)
        } catch {
            alert = errorMapper.alert(for: error, placeName: item.place.name)
        }
    }

    public func dismissAlert() {
        alert = nil
    }

    public func consumeAnnouncement() {
        pendingAnnouncement = nil
    }

    private func applyLoadedPlaces(_ places: [Place]) {
        if places.isEmpty {
            state = .empty
            announce("No places available.")
            return
        }

        let items = places.map { PlaceViewData(place: $0, formatter: coordinateFormatter) }
        state = .loaded(items)
        announce("Loaded \(items.count) \(items.count == 1 ? "place" : "places").")
    }

    private func announce(_ message: String) {
        pendingAnnouncement = AccessibilityAnnouncement(message: message)
    }
}
