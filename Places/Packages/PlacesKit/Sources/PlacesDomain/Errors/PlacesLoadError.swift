/// Errors thrown when fetching remote places fails.
public enum PlacesLoadError: Error, Equatable, Sendable {
    case networkUnavailable
    case serverError(statusCode: Int)
    case invalidResponse
    case decodingFailed
    case cancelled
    case unknown
}
