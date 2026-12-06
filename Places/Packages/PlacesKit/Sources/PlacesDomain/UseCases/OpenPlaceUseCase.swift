public protocol OpenPlaceUseCaseProtocol: Sendable {
    func execute(place: Place) async throws(PlaceOpenError)
}

/// Opens the specified ``Place`` in the modified Wikipedia app.
public struct OpenPlaceUseCase: OpenPlaceUseCaseProtocol {
    private let opener: any PlaceOpening

    public init(opener: any PlaceOpening) {
        self.opener = opener
    }

    public func execute(place: Place) async throws(PlaceOpenError) {
        try await opener.open(place)
    }
}
