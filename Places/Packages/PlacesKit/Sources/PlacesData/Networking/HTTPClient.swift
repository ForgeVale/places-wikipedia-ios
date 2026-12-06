import Foundation

/// Abstraction over HTTP transport enabling deterministic offline testing.
public protocol HTTPClient: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}
