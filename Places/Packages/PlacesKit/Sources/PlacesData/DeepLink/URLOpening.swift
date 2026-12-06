import Foundation

/// Abstraction for opening external URLs, keeping ``PlacesData`` free of UI framework imports.
public protocol URLOpening: Sendable {
    func open(_ url: URL) async -> Bool
}
