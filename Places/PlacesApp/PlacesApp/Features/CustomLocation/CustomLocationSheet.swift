import PlacesPresentation
import SwiftUI

/// Modal sheet combining free-text location search and manual coordinate entry.
struct CustomLocationSheet: View {
    private enum Mode: String, CaseIterable, Identifiable {
        case search = "Search"
        case coordinates = "Coordinates"

        var id: String { rawValue }
    }

    let container: AppContainer

    @Environment(\.dismiss) private var dismiss
    @State private var mode: Mode = .search

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Entry mode", selection: $mode) {
                    ForEach(Mode.allCases) { entryMode in
                        Text(entryMode.rawValue).tag(entryMode)
                    }
                }
                .pickerStyle(.segmented)
                .padding()

                switch mode {
                case .search:
                    LocationSearchView(
                        viewModel: container.locationSearchViewModel,
                        onOpenSucceeded: { dismiss() }
                    )
                case .coordinates:
                    CustomCoordinatesFormView(
                        viewModel: container.customCoordinatesViewModel,
                        onOpenSucceeded: { dismiss() }
                    )
                }
            }
            .navigationTitle("Custom Location")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
        }
        .onDisappear {
            container.locationSearchViewModel.cancelPendingSearch()
        }
    }
}
