import SwiftUI

@main
struct PlacesAppApp: App {
    @State private var container = Self.makeContainer()

    var body: some Scene {
        WindowGroup {
            PlacesRootView(container: container)
        }
    }

    private static func makeContainer() -> AppContainer {
        #if DEBUG
            if UITestingFixtures.isEnabled {
                return UITestingFixtures.makeContainer()
            }
        #endif
        return AppContainer()
    }
}
