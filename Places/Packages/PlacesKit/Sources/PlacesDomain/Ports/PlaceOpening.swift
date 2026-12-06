/// Port for opening a ``Place`` in the external Wikipedia app.
public protocol PlaceOpening: Sendable {
    func open(_ place: Place) async throws(PlaceOpenError)
}
