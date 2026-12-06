/// Field-level validation error for a latitude or longitude text input.
public enum CoordinateFieldError: Error, Equatable, Sendable {
    case empty
    case invalidNumber
    case outOfRange(min: Double, max: Double)
}

/// Aggregated validation error reporting latitude and longitude issues independently.
public struct CustomCoordinateValidationError: Error, Equatable, Sendable {
    public let latitudeError: CoordinateFieldError?
    public let longitudeError: CoordinateFieldError?

    public init(
        latitudeError: CoordinateFieldError?,
        longitudeError: CoordinateFieldError?
    ) {
        self.latitudeError = latitudeError
        self.longitudeError = longitudeError
    }
}
