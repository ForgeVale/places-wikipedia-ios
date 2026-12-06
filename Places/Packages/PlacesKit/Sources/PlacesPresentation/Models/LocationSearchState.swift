/// Explicit UI state machine for free-text location search.
public enum LocationSearchState: Equatable, Sendable {
    case idle
    case searching
    case results([PlaceViewData])
    case noResults(query: String)
    case failed(PlacesErrorViewData)
}
