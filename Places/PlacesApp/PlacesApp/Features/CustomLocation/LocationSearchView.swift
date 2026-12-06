import PlacesPresentation
import SwiftUI

/// Free-text place and address search backed by ``LocationSearchViewModel``.
struct LocationSearchView: View {
    let viewModel: LocationSearchViewModel
    let onOpenSucceeded: () -> Void

    private var queryBinding: Binding<String> {
        Binding(
            get: { viewModel.searchQuery },
            set: { viewModel.updateSearchQuery($0) }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            searchBar
            Divider()
            resultsContent
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .presentationAlert(viewModel.alert) {
            viewModel.dismissAlert()
        }
        .accessibilityAnnouncement(viewModel.pendingAnnouncement) {
            viewModel.consumeAnnouncement()
        }
    }

    private var searchBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)

            TextField("Search place or address", text: queryBinding)
                .textFieldStyle(.roundedBorder)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .onSubmit {
                    Task {
                        await viewModel.submitSearch()
                    }
                }

            if !viewModel.searchQuery.isEmpty {
                Button {
                    viewModel.clearSearch()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                }
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.horizontal)
        .padding(.bottom, 12)
    }

    @ViewBuilder
    private var resultsContent: some View {
        switch viewModel.searchState {
        case .idle:
            ContentUnavailableView(
                "Search Locations",
                systemImage: "magnifyingglass",
                description: Text("Enter a place name or street address to open it in Wikipedia.")
            )

        case .searching:
            ProgressView("Searching…")

        case .results(let items):
            List(items) { item in
                PlaceRowView(
                    item: item,
                    isOpening: viewModel.openingPlaceID == item.id
                ) {
                    Task {
                        if await viewModel.selectResult(item) {
                            onOpenSucceeded()
                        }
                    }
                }
                .disabled(viewModel.openingPlaceID != nil)
            }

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
                .buttonStyle(.borderedProminent)
            }
        }
    }
}
