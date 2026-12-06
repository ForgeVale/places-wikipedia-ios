/// Presentation model for a modal alert triggered by a transient failure.
public struct PresentationAlert: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let message: String
    public let dismissButtonTitle: String

    public init(
        title: String,
        message: String,
        dismissButtonTitle: String = "OK"
    ) {
        self.id = "\(title)|\(message)"
        self.title = title
        self.message = message
        self.dismissButtonTitle = dismissButtonTitle
    }
}
