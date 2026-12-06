import Foundation
import PlacesData
import UIKit

/// Thin UIKit bridge conforming to ``URLOpening``, isolating `UIApplication` from ``PlacesKit``.
nonisolated struct UIApplicationURLOpener: URLOpening {
    private let openHandler: @MainActor @Sendable (URL) async -> Bool

    init(
        openHandler: @escaping @MainActor @Sendable (URL) async -> Bool = { url in
            await UIApplication.shared.open(url)
        }
    ) {
        self.openHandler = openHandler
    }

    func open(_ url: URL) async -> Bool {
        await openHandler(url)
    }
}
