import PlacesPresentation
import SwiftUI
import UIKit

/// Thin UIKit clipboard bridge with VoiceOver confirmation announcements.
enum CoordinateClipboard {
    static func copyCoordinates(for item: PlaceViewData) {
        UIPasteboard.general.string = item.formattedCoordinates
        let message = AppStrings.Accessibility.copiedCoordinatesAnnouncement(title: item.title)
        AccessibilityNotification.Announcement(message).post()
    }
}
