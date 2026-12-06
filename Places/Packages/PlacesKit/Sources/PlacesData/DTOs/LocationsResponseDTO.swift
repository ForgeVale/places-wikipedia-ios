/// Wire representation of the remote locations payload.
struct LocationsResponseDTO: Decodable, Sendable {
    let locations: [LocationDTO]
}

/// Wire representation of a single location item.
///
/// `lat` and `long` are optional so a single malformed item can be skipped
/// without failing the entire payload.
struct LocationDTO: Decodable, Sendable {
    let name: String?
    let lat: Double?
    let long: Double?
}
