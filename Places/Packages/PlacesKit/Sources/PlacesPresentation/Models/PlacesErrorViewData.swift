/// User-facing error display model for recoverable inline error states.
public struct PlacesErrorViewData: Equatable, Sendable {
    public let title: String
    public let message: String
    public let retryActionTitle: String
    public let accessibilityDescription: String

    public init(
        title: String,
        message: String,
        retryActionTitle: String = "Try Again"
    ) {
        self.title = title
        self.message = message
        self.retryActionTitle = retryActionTitle
        self.accessibilityDescription = "\(title). \(message)"
    }
}
