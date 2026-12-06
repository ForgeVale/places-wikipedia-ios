/// Explicit UI state machine for the primary places list.
public enum PlacesListState: Equatable, Sendable {
    case idle
    case loading
    case loaded([PlaceViewData])
    case empty
    case failed(PlacesErrorViewData)
}
