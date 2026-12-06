import PlacesPresentation
import SwiftUI

private struct AccessibilityAnnouncementModifier: ViewModifier {
    let announcement: AccessibilityAnnouncement?
    let onConsume: () -> Void

    func body(content: Content) -> some View {
        content.onChange(of: announcement, initial: true) { _, newValue in
            guard let newValue else {
                return
            }
            AccessibilityNotification.Announcement(newValue.message).post()
            onConsume()
        }
    }
}

extension View {
    func accessibilityAnnouncement(
        _ announcement: AccessibilityAnnouncement?,
        onConsume: @escaping () -> Void
    ) -> some View {
        modifier(AccessibilityAnnouncementModifier(announcement: announcement, onConsume: onConsume))
    }
}
