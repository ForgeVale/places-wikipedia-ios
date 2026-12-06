import Foundation

/// A UI-framework-agnostic announcement to be forwarded to assistive technologies such as VoiceOver.
public struct AccessibilityAnnouncement: Equatable, Sendable {
    public let id: UUID
    public let message: String

    public init(id: UUID = UUID(), message: String) {
        self.id = id
        self.message = message
    }
}
