import PlacesPresentation
import SwiftUI

/// Root adaptive container owning cross-layout state, alerts, announcements, and Compact vs. Regular navigation.
struct PlacesRootView: View {
    private enum CompactDisplayMode: String, CaseIterable, Identifiable, Hashable, Sendable {
        case list
        case map

        var id: String { rawValue }

        var title: String {
            switch self {
            case .list:
                return AppStrings.PlacesList.displayModeList
            case .map:
                return AppStrings.PlacesList.displayModeMap
            }
        }

        var symbolName: String {
            switch self {
            case .list:
                return "list.bullet"
            case .map:
                return "map"
            }
        }

        var accessibilityID: String {
            switch self {
            case .list:
                return AccessibilityID.displayModeList
            case .map:
                return AccessibilityID.displayModeMap
            }
        }

        var shortcutKey: KeyEquivalent {
            switch self {
            case .list:
                return "1"
            case .map:
                return "2"
            }
        }
    }

    private enum Metrics {
        static let activeSegmentMatchID = "places.displayMode.activeSegment"
    }

    let container: AppContainer

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var selectedPlaceID: String?
    @State private var compactDisplayMode: CompactDisplayMode = .list
    @State private var columnVisibility: NavigationSplitViewVisibility = .all
    @State private var activeSheet: AppSheet?
    @Namespace private var displayModeNamespace

    private var viewModel: PlacesListViewModel {
        container.placesListViewModel
    }

    private var loadedItems: [PlaceViewData] {
        if case .loaded(let items) = viewModel.state {
            return items
        }
        return []
    }

    private var isLoaded: Bool {
        if case .loaded = viewModel.state {
            return true
        }
        return false
    }

    private var isLoadingOrRefreshing: Bool {
        viewModel.state == .loading || viewModel.isRefreshing
    }

    var body: some View {
        Group {
            if horizontalSizeClass == .regular {
                regularSplitLayout
            } else {
                compactLayout
            }
        }
        .observeHingePosture {
            if horizontalSizeClass == .regular {
                columnVisibility = .all
            }
        }
        .task {
            await viewModel.loadIfNeeded()
        }
        .onChange(of: loadedItems, initial: true) { _, items in
            reconcileSelection(for: items)
        }
        .onChange(of: horizontalSizeClass) { _, newSizeClass in
            if newSizeClass == .regular {
                columnVisibility = .all
                reconcileSelection(for: loadedItems)
            }
        }
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .customLocation:
                CustomLocationSheet(container: container)
            }
        }
        .presentationAlert(viewModel.alert) {
            viewModel.dismissAlert()
        }
        .accessibilityAnnouncement(viewModel.pendingAnnouncement) {
            viewModel.consumeAnnouncement()
        }
    }

    private var compactLayout: some View {
        NavigationStack {
            compactContent
                .safeAreaInset(edge: .bottom) {
                    if isLoaded {
                        compactDisplayModeSwitcher
                    }
                }
        }
    }

    @ViewBuilder
    private var compactContent: some View {
        if compactDisplayMode == .map, isLoaded {
            PlacesMapView(
                items: loadedItems,
                selectedPlaceID: $selectedPlaceID,
                openingPlaceID: viewModel.openingPlaceID,
                showsCloseButtonOnCard: true,
                onOpen: { item in
                    Task {
                        await viewModel.open(item)
                    }
                }
            )
            .navigationTitle(AppStrings.PlacesList.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                PlacesPrimaryToolbarContent(
                    isRefreshingDisabled: isLoadingOrRefreshing,
                    onRefresh: {
                        Task {
                            await viewModel.refresh()
                        }
                    },
                    onAddCustomLocation: { activeSheet = .customLocation }
                )
            }
        } else {
            PlacesListScreen(
                viewModel: viewModel,
                selectionMode: .directOpen(
                    onShowOnMap: { item in
                        selectedPlaceID = item.id
                        withAnimation(AccessibleMotion.crossFade(reduceMotion: reduceMotion)) {
                            compactDisplayMode = .map
                        }
                    }
                ),
                onOpenCustomLocation: { activeSheet = .customLocation }
            )
        }
    }

    private enum SegmentStyle: String {
        case iconAndTitle
        case titleOnly
        case iconOnly
    }

    private var compactDisplayModeSwitcher: some View {
        AdaptiveGlassGroup(spacing: PlacesTheme.Spacing.xxSmall) {
            ViewThatFits(in: .horizontal) {
                displayModePill(style: .iconAndTitle)
                displayModePill(style: .titleOnly)
                displayModePill(style: .iconOnly)
            }
        }
        .padding(.horizontal, PlacesTheme.Spacing.medium)
        .padding(.bottom, PlacesTheme.Spacing.xSmall)
    }

    private func displayModePill(style: SegmentStyle) -> some View {
        HStack(spacing: PlacesTheme.Spacing.xxSmall) {
            ForEach(CompactDisplayMode.allCases) { mode in
                displayModeButton(for: mode, style: style)
            }
        }
        .padding(PlacesTheme.Spacing.xxSmall)
        .adaptiveFloatingSurface(in: Capsule(), interactive: true)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.displayModePicker)
    }

    private func displayModeButton(for mode: CompactDisplayMode, style: SegmentStyle) -> some View {
        let isSelected = compactDisplayMode == mode

        return Button {
            withAnimation(AccessibleMotion.spring(reduceMotion: reduceMotion)) {
                compactDisplayMode = mode
            }
        } label: {
            segmentLabel(for: mode, style: style)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isSelected ? .white : .primary)
                .padding(.horizontal, PlacesTheme.Spacing.medium)
                .frame(minHeight: PlacesTheme.HitTarget.minimum)
                .background {
                    if isSelected {
                        selectedSegmentFill(for: style)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .keyboardShortcut(mode.shortcutKey, modifiers: .command)
        .adaptiveGlassEffectID("\(mode.rawValue).\(style.rawValue)", in: displayModeNamespace)
        .accessibilityIdentifier(mode.accessibilityID)
        .accessibilityLabel(mode.title)
        .accessibilityInputLabels([mode.title])
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    @ViewBuilder
    private func segmentLabel(for mode: CompactDisplayMode, style: SegmentStyle) -> some View {
        switch style {
        case .iconAndTitle:
            HStack(spacing: PlacesTheme.Spacing.xSmall) {
                Image(systemName: mode.symbolName)
                    .accessibilityHidden(true)
                Text(mode.title)
                    .fixedSize(horizontal: true, vertical: false)
            }
        case .titleOnly:
            Text(mode.title)
                .fixedSize(horizontal: true, vertical: false)
        case .iconOnly:
            Image(systemName: mode.symbolName)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private func selectedSegmentFill(for style: SegmentStyle) -> some View {
        if reduceMotion {
            Capsule()
                .fill(Color.prominentActionFill)
        } else {
            Capsule()
                .fill(Color.prominentActionFill)
                .matchedGeometryEffect(
                    id: "\(Metrics.activeSegmentMatchID).\(style.rawValue)",
                    in: displayModeNamespace
                )
        }
    }

    private var regularSplitLayout: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            PlacesListScreen(
                viewModel: viewModel,
                selectionMode: .selectAndQuickOpen(selectedPlaceID: $selectedPlaceID),
                onOpenCustomLocation: { activeSheet = .customLocation }
            )
            .navigationSplitViewColumnWidth(
                min: PlacesTheme.SplitColumn.minimumWidth,
                ideal: PlacesTheme.SplitColumn.idealWidth,
                max: PlacesTheme.SplitColumn.maximumWidth
            )
        } detail: {
            if viewModel.state == .idle || viewModel.state == .loading {
                Color.surfaceCanvas
                    .ignoresSafeArea()
                    .toolbarBackground(.hidden, for: .navigationBar)
            } else {
                PlacesMapView(
                    items: loadedItems,
                    selectedPlaceID: $selectedPlaceID,
                    openingPlaceID: viewModel.openingPlaceID,
                    showsCloseButtonOnCard: false,
                    onOpen: { item in
                        Task {
                            await viewModel.open(item)
                        }
                    }
                )
                .toolbarBackground(.hidden, for: .navigationBar)
            }
        }
        .navigationSplitViewStyle(.balanced)
    }

    private func reconcileSelection(for items: [PlaceViewData]) {
        guard !items.isEmpty else {
            selectedPlaceID = nil
            return
        }

        let currentSelectionStillExists =
            selectedPlaceID.map { id in
                items.contains { $0.id == id }
            } ?? false

        if !currentSelectionStillExists {
            selectedPlaceID = horizontalSizeClass == .regular ? items.first?.id : nil
        }
    }
}
