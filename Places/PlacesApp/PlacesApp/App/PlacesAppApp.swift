import SwiftUI

@main
struct PlacesAppApp: App {
    @State private var container = AppContainer()

    var body: some Scene {
        WindowGroup {
            PlacesListScreen(container: container)
        }
    }
}
