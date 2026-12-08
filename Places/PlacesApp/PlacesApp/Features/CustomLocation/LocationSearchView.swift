import PlacesPresentation
import SwiftUI

/// Free-text place and address search backed by ``LocationSearchViewModel``.
struct LocationSearchView: View {
    let viewModel: LocationSearchViewModel
    let onOpenSucceeded: () -> Void

    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @FocusState private var isSearchFocused: Bool
    @State private var openSuccessCount = 0

    private var queryBinding: Binding<String> {
        Binding(
            get: { viewModel.searchQuery },
            set: { viewModel.updateSearchQuery($0) }
        )
    }

    private var searchBarShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: PlacesTheme.Radius.small, style: .continuous)
    }

    private var searchBarBorderWidth: CGFloat {
        colorSchemeContrast == .increased ? PlacesTheme.Border.highContrast : PlacesTheme.Border.hairline
    }

    var body: some View {
        VStack(spacing: 0) {
            searchBar
            resultsContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color.surfaceCanvas)
        .sensoryFeedback(.success, trigger: openSuccessCount)
        .presentationAlert(viewModel.alert) {
            viewModel.dismissAlert()
        }
        .accessibilityAnnouncement(viewModel.pendingAnnouncement) {
            viewModel.consumeAnnouncement()
        }
        .onDisappear {
            viewModel.cancelPendingSearch()
        }
    }

    private var searchBar: some View {
        HStack(spacing: PlacesTheme.Spacing.xSmall) {
            Image(systemName: "magnifyingglass")
                .font(.body.weight(.medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            TextField(AppStrings.CustomLocation.searchPlaceholder, text: queryBinding)
                .font(.body)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .focused($isSearchFocused)
                .frame(minHeight: PlacesTheme.HitTarget.minimum)
                .accessibilityIdentifier(AccessibilityID.searchField)
                .onSubmit {
                    Task {
                        await viewModel.submitSearch()
                    }
                }

            if !viewModel.searchQuery.isEmpty {
                Button {
                    viewModel.clearSearch()
                    isSearchFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .frame(minWidth: PlacesTheme.HitTarget.minimum, minHeight: PlacesTheme.HitTarget.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(AccessibilityID.clearSearchButton)
                .accessibilityLabel(AppStrings.CustomLocation.clearSearch)
                .accessibilityInputLabels([AppStrings.CustomLocation.clearSearch, AppStrings.CustomLocation.clearShort])
            }
        }
        .padding(.leading, PlacesTheme.Spacing.small)
        .padding(.trailing, viewModel.searchQuery.isEmpty ? PlacesTheme.Spacing.small : PlacesTheme.Spacing.xxSmall)
        .background(Color.surfaceCard, in: searchBarShape)
        .overlay {
            searchBarShape.strokeBorder(Color.hairlineBorder, lineWidth: searchBarBorderWidth)
        }
        .padding(.horizontal, PlacesTheme.Spacing.medium)
        .padding(.bottom, PlacesTheme.Spacing.small)
    }

    @ViewBuilder
    private var resultsContent: some View {
        switch viewModel.searchState {
        case .idle:
            ContentUnavailableView(
                AppStrings.CustomLocation.searchIdleTitle,
                systemImage: "magnifyingglass",
                description: Text(AppStrings.CustomLocation.searchIdleDescription)
            )

        case .searching:
            VStack(spacing: PlacesTheme.Spacing.small) {
                ProgressView()
                Text(AppStrings.CustomLocation.searching)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .accessibilityElement(children: .combine)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .results(let items):
            List(items) { item in
                PlaceRowView(
                    item: item,
                    isOpening: viewModel.openingPlaceID == item.id
                ) {
                    selectResult(item)
                }
                .disabled(viewModel.openingPlaceID != nil)
                .listRowBackground(Color.surfaceCard)
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)

        case .noResults(let query):
            ContentUnavailableView.search(text: query)

        case .failed(let error):
            ContentUnavailableView {
                Label(error.title, systemImage: "exclamationmark.triangle")
            } description: {
                Text(error.message)
            } actions: {
                Button(error.retryActionTitle) {
                    Task {
                        await viewModel.submitSearch()
                    }
                }
                .adaptiveProminentButtonStyle()
            }
        }
    }

    private func selectResult(_ item: PlaceViewData) {
        isSearchFocused = false
        Task {
            if await viewModel.selectResult(item) {
                openSuccessCount &+= 1
                onOpenSucceeded()
            }
        }
    }
}
