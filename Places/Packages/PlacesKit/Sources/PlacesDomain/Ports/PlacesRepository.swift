/// Port for retrieving the list of suggested places.
public protocol PlacesRepository: Sendable {
    func fetchPlaces() async throws(PlacesLoadError) -> [Place]
}
