/// A validated geographic coordinate guaranteed to have finite latitude in `[-90, 90]`
/// and finite longitude in `[-180, 180]`.
public struct Coordinate: Hashable, Sendable {
    public static let latitudeRange: ClosedRange<Double> = -90.0...90.0
    public static let longitudeRange: ClosedRange<Double> = -180.0...180.0

    public let latitude: Double
    public let longitude: Double

    public init(latitude: Double, longitude: Double) throws(CoordinateError) {
        guard latitude.isFinite else {
            throw .nonFiniteLatitude
        }
        guard Self.latitudeRange.contains(latitude) else {
            throw .latitudeOutOfRange(latitude)
        }
        guard longitude.isFinite else {
            throw .nonFiniteLongitude
        }
        guard Self.longitudeRange.contains(longitude) else {
            throw .longitudeOutOfRange(longitude)
        }

        // Normalize negative zero (-0.0) to 0.0 for consistent equality, hashing, and formatting.
        self.latitude = latitude == 0 ? 0 : latitude
        self.longitude = longitude == 0 ? 0 : longitude
    }

    /// Internal initializer for callers in ``PlacesDomain`` that have already validated finiteness and bounds.
    init(validatedLatitude: Double, validatedLongitude: Double) {
        self.latitude = validatedLatitude == 0 ? 0 : validatedLatitude
        self.longitude = validatedLongitude == 0 ? 0 : validatedLongitude
    }
}
