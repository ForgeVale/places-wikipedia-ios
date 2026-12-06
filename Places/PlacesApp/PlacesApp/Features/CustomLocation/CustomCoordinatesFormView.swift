import PlacesPresentation
import SwiftUI

/// Manual coordinate entry form with inline validation errors and VoiceOver focus guidance.
struct CustomCoordinatesFormView: View {
    private enum AccessibilityField: Hashable {
        case latitude
        case longitude
    }

    @Bindable var viewModel: CustomCoordinatesViewModel
    let onOpenSucceeded: () -> Void

    @AccessibilityFocusState private var accessibilityFocus: AccessibilityField?

    var body: some View {
        Form {
            Section {
                TextField("Name (optional)", text: $viewModel.customName)
            } header: {
                Text("Location Name")
            }

            Section {
                TextField("Latitude (e.g. 52.3547)", text: $viewModel.latitudeInput)
                    .keyboardType(.numbersAndPunctuation)
                    .autocorrectionDisabled()
                    .accessibilityFocused($accessibilityFocus, equals: .latitude)

                if let latitudeError = viewModel.latitudeError {
                    Label(latitudeError, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }

                TextField("Longitude (e.g. 4.8339)", text: $viewModel.longitudeInput)
                    .keyboardType(.numbersAndPunctuation)
                    .autocorrectionDisabled()
                    .accessibilityFocused($accessibilityFocus, equals: .longitude)

                if let longitudeError = viewModel.longitudeError {
                    Label(longitudeError, systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            } header: {
                Text("Coordinates")
            } footer: {
                Text("Enter decimal degrees: latitude between -90 and 90, longitude between -180 and 180.")
            }

            Section {
                Button {
                    submitCoordinates()
                } label: {
                    HStack {
                        Text("Open in Wikipedia")
                        Spacer()
                        if viewModel.isOpening {
                            ProgressView()
                                .accessibilityHidden(true)
                        }
                    }
                }
                .disabled(viewModel.isOpening)
            }
        }
        .presentationAlert(viewModel.alert) {
            viewModel.dismissAlert()
        }
        .accessibilityAnnouncement(viewModel.pendingAnnouncement) {
            viewModel.consumeAnnouncement()
        }
    }

    private func submitCoordinates() {
        Task {
            if await viewModel.submit() {
                viewModel.clear()
                onOpenSucceeded()
            } else if viewModel.latitudeError != nil {
                accessibilityFocus = .latitude
            } else if viewModel.longitudeError != nil {
                accessibilityFocus = .longitude
            }
        }
    }
}
