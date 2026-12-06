import PlacesPresentation
import SwiftUI

/// Primary screen displaying fetched places and providing entry into custom location selection.
struct PlacesListScreen: View {
    let container: AppContainer

    @State private var activeSheet: AppSheet?

    private var viewModel: PlacesListViewModel {
        container.placesListViewModel
    }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Places")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            activeSheet = .customLocation
                        } label: {
                            Label("Custom Location", systemImage: "plus")
                        }
                    }
                }
        }
        .task {
            await viewModel.loadIfNeeded()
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

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle, .loading:
            ProgressView("Loading places…")

        case .loaded(let items):
            List(items) { item in
                PlaceRowView(
                    item: item,
                    isOpening: viewModel.openingPlaceID == item.id
                ) {
                    Task {
                        await viewModel.open(item)
                    }
                }
                .disabled(viewModel.openingPlaceID != nil)
            }
            .refreshable {
                await viewModel.refresh()
            }

        case .empty:
            ContentUnavailableView {
                Label("No Places", systemImage: "mappin.slash")
            } description: {
                Text("No locations were returned.")
            } actions: {
                Button("Refresh") {
                    Task {
                        await viewModel.loadPlaces()
                    }
                }
                .buttonStyle(.borderedProminent)
            }

        case .failed(let error):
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
                .buttonStyle(.borderedProminent)
            }
        }
    }
}
