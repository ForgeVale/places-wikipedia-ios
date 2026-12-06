/// Errors thrown when opening a place in the Wikipedia application fails.
public enum PlaceOpenError: Error, Equatable, Sendable {
    case invalidURL
    case cannotOpenApplication
}
