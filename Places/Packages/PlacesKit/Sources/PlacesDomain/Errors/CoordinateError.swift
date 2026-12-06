/// Errors thrown when constructing a ``Coordinate`` with invalid geographic values.
public enum CoordinateError: Error, Equatable, Sendable {
    case nonFiniteLatitude
    case latitudeOutOfRange(Double)
    case nonFiniteLongitude
    case longitudeOutOfRange(Double)
}
