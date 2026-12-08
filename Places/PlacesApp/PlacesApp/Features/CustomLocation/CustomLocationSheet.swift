import PlacesPresentation
import SwiftUI

/// Unified modal sheet combining free-text location search and manual coordinate entry.
struct CustomLocationSheet: View {
    private enum Mode: String, CaseIterable, Identifiable {
        case search
        case coordinates

        var id: String { rawValue }

        var title: String {
            switch self {
            case .search:
                return AppStrings.CustomLocation.searchMode
            case .coordinates:
                return AppStrings.CustomLocation.coordinatesMode
            }
        }
    }

    let container: AppContainer

    @Environment(\.dismiss) private var dismiss
    @State private var mode: Mode = .search

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                modePicker
                modeContent
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(AccessibilityID.customLocationSheet)
            .background(Color.surfaceCanvas)
            .navigationTitle(AppStrings.Common.customLocation)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppStrings.Common.close) {
                        dismiss()
                    }
                    .accessibilityIdentifier(AccessibilityID.closeCustomLocationButton)
                    .accessibilityInputLabels([AppStrings.Common.close, AppStrings.Accessibility.dismissShort])
                }
            }
        }
        .presentationDragIndicator(.visible)
        .onDisappear {
            container.locationSearchViewModel.cancelPendingSearch()
        }
    }

    private var modePicker: some View {
        Picker(AppStrings.CustomLocation.entryMode, selection: $mode) {
            ForEach(Mode.allCases) { entryMode in
                Text(entryMode.title).tag(entryMode)
            }
        }
        .pickerStyle(.segmented)
        .padding(.horizontal, PlacesTheme.Spacing.medium)
        .padding(.vertical, PlacesTheme.Spacing.small)
        .accessibilityIdentifier(AccessibilityID.customLocationModePicker)
    }

    @ViewBuilder
    private var modeContent: some View {
        switch mode {
        case .search:
            LocationSearchView(
                viewModel: container.locationSearchViewModel,
                onOpenSucceeded: { dismiss() }
            )
        case .coordinates:
            CustomCoordinatesFormView(
                viewModel: container.customCoordinatesViewModel,
                coordinateFormatter: container.coordinateFormatter,
                onOpenSucceeded: { dismiss() }
            )
        }
    }
}
