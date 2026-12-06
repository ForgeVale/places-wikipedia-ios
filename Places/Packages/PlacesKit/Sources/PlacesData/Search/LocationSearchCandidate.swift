/// Sendable value representation of a raw location search match,
/// decoupling ``MapKitLocationSearchService`` from non-Sendable MapKit types.
public struct LocationSearchCandidate: Equatable, Sendable {
    public let name: String?
    public let subtitle: String?
    public let latitude: Double
    public let longitude: Double

    public init(
        name: String?,
        subtitle: String?,
        latitude: Double,
        longitude: Double
    ) {
        self.name = name
        self.subtitle = subtitle
        self.latitude = latitude
        self.longitude = longitude
    }
}
