/// Abstraction over location search execution enabling deterministic offline testing.
public protocol LocationSearchExecuting: Sendable {
    func search(query: String) async throws -> [LocationSearchCandidate]
}
