import PlacesPresentation
import SwiftUI

/// Selection strategy for ``PlacesListScreen`` depending on compact vs. regular split-view layout.
enum PlacesListSelectionMode {
    case directOpen(onShowOnMap: (PlaceViewData) -> Void)
    case selectAndQuickOpen(selectedPlaceID: Binding<String?>)
}

/// Primary list screen displaying fetched places, accessible skeleton loading, empty, and error states.
struct PlacesListScreen: View {
    private enum Metrics {
        static let skeletonRowCount = 5
        static let skeletonTitleWidth: CGFloat = 150
        static let skeletonSubtitleWidth: CGFloat = 210
        static let skeletonTitleHeight: CGFloat = 14
        static let skeletonSubtitleHeight: CGFloat = 10
        static let skeletonIconOpacity: Double = 0.25
        static let skeletonTitleOpacity: Double = 0.28
        static let skeletonSubtitleOpacity: Double = 0.2
        static let selectedRowTintOpacity: Double = 0.1
    }

    let viewModel: PlacesListViewModel
    let selectionMode: PlacesListSelectionMode
    let showsRefreshConfirmation: Bool
    let onRefresh: () async -> Void
    let onOpenCustomLocation: () -> Void

    @ScaledMetric(relativeTo: .body) private var skeletonIconSize = PlacesTheme.IconWell.baseSize

    private var isLoadingOrRefreshing: Bool {
        viewModel.state == .loading || viewModel.isRefreshing
    }

    var body: some View {
        content
            .navigationTitle(AppStrings.PlacesList.title)
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                PlacesPrimaryToolbarContent(
                    isRefreshing: viewModel.isRefreshing,
                    didRefresh: showsRefreshConfirmation,
                    isRefreshingDisabled: isLoadingOrRefreshing,
                    onRefresh: onRefresh,
                    onAddCustomLocation: onOpenCustomLocation
                )
            }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle, .loading:
            skeletonList

        case .loaded(let items):
            loadedList(items)

        case .empty:
            emptyStateView

        case .failed(let error):
            failedStateView(error)
        }
    }

    private var skeletonList: some View {
        List {
            ForEach(0..<Metrics.skeletonRowCount, id: \.self) { _ in
                HStack(spacing: PlacesTheme.Spacing.small) {
                    Circle()
                        .fill(Color.secondary.opacity(Metrics.skeletonIconOpacity))
                        .frame(width: skeletonIconSize, height: skeletonIconSize)

                    VStack(alignment: .leading, spacing: PlacesTheme.Spacing.xSmall) {
                        Capsule()
                            .fill(Color.secondary.opacity(Metrics.skeletonTitleOpacity))
                            .frame(width: Metrics.skeletonTitleWidth, height: Metrics.skeletonTitleHeight)

                        Capsule()
                            .fill(Color.secondary.opacity(Metrics.skeletonSubtitleOpacity))
                            .frame(width: Metrics.skeletonSubtitleWidth, height: Metrics.skeletonSubtitleHeight)
                    }
                }
                .padding(.vertical, PlacesTheme.Spacing.xxSmall)
                .listRowBackground(Color.surfaceCard)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.surfaceCanvas)
        .accessibleShimmer()
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(AppStrings.PlacesList.loadingAccessibility)
    }

    private func loadedList(_ items: [PlaceViewData]) -> some View {
        List(items) { item in
            let isSelected = isItemSelected(item)
            PlaceRowView(
                item: item,
                isOpening: viewModel.openingPlaceID == item.id,
                interactionMode: rowInteractionMode(for: item, isSelected: isSelected),
                onShowOnMap: showOnMapAction(for: item)
            ) {
                Task {
                    await viewModel.open(item)
                }
            }
            .disabled(viewModel.openingPlaceID != nil)
            .listRowBackground(rowBackground(isSelected: isSelected))
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.surfaceCanvas)
        .refreshable {
            await onRefresh()
        }
        .accessibilityIdentifier(AccessibilityID.placesList)
    }

    private var emptyStateView: some View {
        ContentUnavailableView {
            Label(AppStrings.PlacesList.emptyTitle, systemImage: "mappin.slash.circle")
        } description: {
            Text(AppStrings.PlacesList.emptyDescription)
        } actions: {
            Button(AppStrings.Common.refresh) {
                Task {
                    await viewModel.loadPlaces()
                }
            }
            .adaptiveProminentButtonStyle()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.surfaceCanvas)
    }

    private func failedStateView(_ error: PlacesErrorViewData) -> some View {
        ContentUnavailableView {
            Label(error.title, systemImage: "exclamationmark.triangle")
        } description: {
            Text(error.message)
        } actions: {
            Button(error.retryActionTitle) {
                Task {
                    await viewModel.loadPlaces()
                }
            }
            .adaptiveProminentButtonStyle()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.surfaceCanvas)
    }

    private func isItemSelected(_ item: PlaceViewData) -> Bool {
        switch selectionMode {
        case .directOpen:
            return false
        case .selectAndQuickOpen(let selectedPlaceID):
            return selectedPlaceID.wrappedValue == item.id
        }
    }

    private func rowInteractionMode(for item: PlaceViewData, isSelected: Bool) -> PlaceRowInteractionMode {
        switch selectionMode {
        case .directOpen:
            return .directOpen
        case .selectAndQuickOpen(let selectedPlaceID):
            return .selectAndQuickOpen(isSelected: isSelected) {
                selectedPlaceID.wrappedValue = item.id
            }
        }
    }

    private func showOnMapAction(for item: PlaceViewData) -> (() -> Void)? {
        switch selectionMode {
        case .directOpen(let onShowOnMap):
            return { onShowOnMap(item) }
        case .selectAndQuickOpen:
            return nil
        }
    }

    private func rowBackground(isSelected: Bool) -> some View {
        ZStack {
            Color.surfaceCard
            if isSelected {
                Color.accentColor.opacity(Metrics.selectedRowTintOpacity)
            }
        }
    }
}

/// Shared primary toolbar actions (Refresh `⌘R` and Custom Location `⌘N`) reused across List and Map modes.
struct PlacesPrimaryToolbarContent: ToolbarContent {
    let isRefreshing: Bool
    let didRefresh: Bool
    let isRefreshingDisabled: Bool
    let onRefresh: () async -> Void
    let onAddCustomLocation: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Button {
                Task {
                    await onRefresh()
                }
            } label: {
                if isRefreshing {
                    ProgressView()
                        .accessibilityHidden(true)
                } else if didRefresh {
                    Label(AppStrings.Accessibility.placesRefreshed, systemImage: "checkmark")
                } else {
                    Label(AppStrings.Common.refresh, systemImage: "arrow.clockwise")
                }
            }
            .disabled(isRefreshingDisabled)
            .keyboardShortcut("r", modifiers: .command)
            .accessibilityIdentifier(AccessibilityID.refreshButton)
            .accessibilityLabel(AppStrings.Accessibility.refreshPlaces)
            .accessibilityInputLabels([AppStrings.Common.refresh, AppStrings.Accessibility.refreshPlaces])
        }

        ToolbarItem(placement: .topBarTrailing) {
            Button(action: onAddCustomLocation) {
                Label(AppStrings.Common.customLocation, systemImage: "plus")
            }
            .keyboardShortcut("n", modifiers: .command)
            .accessibilityIdentifier(AccessibilityID.customLocationButton)
            .accessibilityLabel(AppStrings.Common.customLocation)
            .accessibilityInputLabels([AppStrings.Common.customLocation, AppStrings.Accessibility.addShort])
        }
    }
}
