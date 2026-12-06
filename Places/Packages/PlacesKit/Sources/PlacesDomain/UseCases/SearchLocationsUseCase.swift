public protocol SearchLocationsUseCaseProtocol: Sendable {
    func execute(query: String) async throws(LocationSearchError) -> [Place]
}

/// Validates and trims a free-text search query before delegating to ``LocationSearching``.
public struct SearchLocationsUseCase: SearchLocationsUseCaseProtocol {
    private let searchService: any LocationSearching

    public init(searchService: any LocationSearching) {
        self.searchService = searchService
    }

    public func execute(query: String) async throws(LocationSearchError) -> [Place] {
        guard let normalizedQuery = query.trimmedNonEmpty else {
            throw .emptyQuery
        }
        return try await searchService.search(query: normalizedQuery)
    }
}
