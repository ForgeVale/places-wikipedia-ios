/// Port for searching geographic places by name or street address.
public protocol LocationSearching: Sendable {
    func search(query: String) async throws(LocationSearchError) -> [Place]
}
