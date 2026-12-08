import PlacesPresentation
import SwiftUI

/// Manual coordinate entry form with live map preview, keyboard ergonomics, inline validation, and VoiceOver focus.
struct CustomCoordinatesFormView: View {
    private enum FocusField: Hashable {
        case name
        case latitude
        case longitude
    }

    private enum AccessibilityField: Hashable {
        case latitude
        case longitude
    }

    @Bindable var viewModel: CustomCoordinatesViewModel
    let coordinateFormatter: CoordinateFormatter
    let onOpenSucceeded: () -> Void

    @FocusState private var focusedField: FocusField?
    @AccessibilityFocusState private var accessibilityFocus: AccessibilityField?

    @State private var successFeedbackCount = 0
    @State private var errorFeedbackCount = 0

    private var canMoveToPreviousField: Bool {
        focusedField == .latitude || focusedField == .longitude
    }

    private var canMoveToNextField: Bool {
        focusedField == .name || focusedField == .latitude
    }

    private var isCoordinateFieldFocused: Bool {
        focusedField == .latitude || focusedField == .longitude
    }

    var body: some View {
        Form {
            Section {
                CoordinatePreviewMap(
                    latitudeInput: viewModel.latitudeInput,
                    longitudeInput: viewModel.longitudeInput,
                    customName: viewModel.customName,
                    formatter: coordinateFormatter
                )
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)

            Section {
                TextField(AppStrings.CustomLocation.namePlaceholder, text: $viewModel.customName)
                    .submitLabel(.next)
                    .focused($focusedField, equals: .name)
                    .accessibilityIdentifier(AccessibilityID.customNameField)
                    .onSubmit {
                        focusedField = .latitude
                    }
            } header: {
                Text(AppStrings.CustomLocation.locationNameHeader)
                    .accessibilityAddTraits(.isHeader)
            }
            .listRowBackground(Color.surfaceCard)

            Section {
                VStack(alignment: .leading, spacing: PlacesTheme.Spacing.xxSmall) {
                    TextField(AppStrings.CustomLocation.latitudePlaceholder, text: $viewModel.latitudeInput)
                        .font(.body.monospacedDigit())
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled()
                        .submitLabel(.next)
                        .focused($focusedField, equals: .latitude)
                        .accessibilityFocused($accessibilityFocus, equals: .latitude)
                        .accessibilityIdentifier(AccessibilityID.latitudeField)
                        .onSubmit {
                            focusedField = .longitude
                        }

                    if let latitudeError = viewModel.latitudeError {
                        validationErrorBanner(latitudeError)
                    }
                }

                VStack(alignment: .leading, spacing: PlacesTheme.Spacing.xxSmall) {
                    TextField(AppStrings.CustomLocation.longitudePlaceholder, text: $viewModel.longitudeInput)
                        .font(.body.monospacedDigit())
                        .keyboardType(.numbersAndPunctuation)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .focused($focusedField, equals: .longitude)
                        .accessibilityFocused($accessibilityFocus, equals: .longitude)
                        .accessibilityIdentifier(AccessibilityID.longitudeField)
                        .onSubmit {
                            submitCoordinates()
                        }

                    if let longitudeError = viewModel.longitudeError {
                        validationErrorBanner(longitudeError)
                    }
                }
            } header: {
                Text(AppStrings.CustomLocation.coordinatesHeader)
                    .accessibilityAddTraits(.isHeader)
            } footer: {
                Text(AppStrings.CustomLocation.coordinatesFooter)
            }
            .listRowBackground(Color.surfaceCard)

            Section {
                Button(action: submitCoordinates) {
                    HStack(spacing: PlacesTheme.Spacing.xSmall) {
                        if viewModel.isOpening {
                            ProgressView()
                                .tint(.white)
                                .accessibilityHidden(true)
                        } else {
                            Image(systemName: "arrow.up.forward.app")
                                .accessibilityHidden(true)
                        }

                        Text(AppStrings.Common.openInWikipedia)
                            .fontWeight(.semibold)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity)
                }
                .frame(minHeight: PlacesTheme.HitTarget.minimum)
                .adaptiveProminentButtonStyle()
                .controlSize(.large)
                .disabled(viewModel.isOpening)
                .accessibilityIdentifier(AccessibilityID.submitCoordinatesButton)
            }
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)
        }
        .scrollContentBackground(.hidden)
        .background(Color.surfaceCanvas)
        .scrollDismissesKeyboard(.interactively)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Button(action: moveToPreviousField) {
                    Image(systemName: "chevron.up")
                }
                .disabled(!canMoveToPreviousField)
                .accessibilityLabel(AppStrings.CustomLocation.previousField)

                Button(action: moveToNextField) {
                    Image(systemName: "chevron.down")
                }
                .disabled(!canMoveToNextField)
                .accessibilityLabel(AppStrings.CustomLocation.nextField)

                if isCoordinateFieldFocused {
                    Button(action: toggleFocusedCoordinateSign) {
                        Image(systemName: "plus.forwardslash.minus")
                    }
                    .accessibilityLabel(AppStrings.CustomLocation.toggleSign)
                    .accessibilityInputLabels([
                        AppStrings.CustomLocation.toggleSign,
                        AppStrings.CustomLocation.toggleSignShort,
                    ])
                }

                Spacer()

                Button(AppStrings.CustomLocation.done) {
                    focusedField = nil
                }
                .fontWeight(.semibold)
            }
        }
        .sensoryFeedback(.success, trigger: successFeedbackCount)
        .sensoryFeedback(.error, trigger: errorFeedbackCount)
        .presentationAlert(viewModel.alert) {
            viewModel.dismissAlert()
        }
        .accessibilityAnnouncement(viewModel.pendingAnnouncement) {
            viewModel.consumeAnnouncement()
        }
    }

    private func validationErrorBanner(_ message: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: PlacesTheme.Spacing.xSmall) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.validationError)
                .accessibilityHidden(true)

            Text(message)
                .font(.footnote.weight(.medium))
                .foregroundStyle(Color.validationError)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func moveToPreviousField() {
        switch focusedField {
        case .longitude:
            focusedField = .latitude
        case .latitude:
            focusedField = .name
        case .name, nil:
            break
        }
    }

    private func moveToNextField() {
        switch focusedField {
        case .name:
            focusedField = .latitude
        case .latitude:
            focusedField = .longitude
        case .longitude, nil:
            break
        }
    }

    private func toggleFocusedCoordinateSign() {
        switch focusedField {
        case .latitude:
            viewModel.latitudeInput = Self.toggledSign(for: viewModel.latitudeInput)
        case .longitude:
            viewModel.longitudeInput = Self.toggledSign(for: viewModel.longitudeInput)
        case .name, nil:
            break
        }
    }

    private func submitCoordinates() {
        Task {
            if await viewModel.submit() {
                successFeedbackCount &+= 1
                focusedField = nil
                viewModel.clear()
                onOpenSucceeded()
            } else if viewModel.latitudeError != nil {
                errorFeedbackCount &+= 1
                focusedField = .latitude
                accessibilityFocus = .latitude
            } else if viewModel.longitudeError != nil {
                errorFeedbackCount &+= 1
                focusedField = .longitude
                accessibilityFocus = .longitude
            } else if viewModel.alert != nil {
                focusedField = nil
            }
        }
    }

    /// Flips the leading sign of a numeric coordinate string, normalizing Unicode minus (`−`) and `+`.
    nonisolated static func toggledSign(for rawInput: String) -> String {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return "-"
        }
        if trimmed.hasPrefix("-") || trimmed.hasPrefix("\u{2212}") {
            return trimmed.dropFirst().trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if trimmed.hasPrefix("+") {
            let magnitude = trimmed.dropFirst().trimmingCharacters(in: .whitespacesAndNewlines)
            return "-" + magnitude
        }
        return "-" + trimmed
    }
}
