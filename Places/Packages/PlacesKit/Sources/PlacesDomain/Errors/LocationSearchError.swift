/// Errors thrown when searching for a location by name or address fails.
public enum LocationSearchError: Error, Equatable, Sendable {
    case emptyQuery
    case networkUnavailable
    case searchFailed
    case cancelled
}
