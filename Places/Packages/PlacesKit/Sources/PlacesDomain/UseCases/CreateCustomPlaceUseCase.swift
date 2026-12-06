public protocol CreateCustomPlaceUseCaseProtocol: Sendable {
    func execute(
        name: String?,
        latitude: String,
        longitude: String
    ) -> Result<Place, CustomCoordinateValidationError>
}

/// Validates user-entered coordinate strings and constructs a ``Place``.
public struct CreateCustomPlaceUseCase: CreateCustomPlaceUseCaseProtocol {
    private let parser: CoordinateParser

    public init(parser: CoordinateParser = CoordinateParser()) {
        self.parser = parser
    }

    public func execute(
        name: String?,
        latitude: String,
        longitude: String
    ) -> Result<Place, CustomCoordinateValidationError> {
        parser.parse(latitude: latitude, longitude: longitude).map { coordinate in
            Place(name: name, coordinate: coordinate)
        }
    }
}
