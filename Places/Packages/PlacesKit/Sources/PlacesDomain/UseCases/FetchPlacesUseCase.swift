public protocol FetchPlacesUseCaseProtocol: Sendable {
    func execute() async throws(PlacesLoadError) -> [Place]
}

/// Fetches the list of places from the configured ``PlacesRepository``.
public struct FetchPlacesUseCase: FetchPlacesUseCaseProtocol {
    private let repository: any PlacesRepository

    public init(repository: any PlacesRepository) {
        self.repository = repository
    }

    public func execute() async throws(PlacesLoadError) -> [Place] {
        try await repository.fetchPlaces()
    }
}
