import PlacesPresentation
import SwiftUI

/// Floating Liquid Glass detail card hovering over the map with prominent Wikipedia launch and copy actions.
struct SelectedPlaceCard: View {
    private enum Metrics {
        static let maximumCardWidth: CGFloat = 460
        static let copyConfirmationDuration: Duration = .milliseconds(1600)
    }

    let item: PlaceViewData
    let isOpening: Bool
    let isActionDisabled: Bool
    let showsCloseButton: Bool
    let onOpen: () -> Void
    let onClose: (() -> Void)?

    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var didCopy = false
    @State private var copyFeedbackCount = 0
    @State private var copyResetTask: Task<Void, Never>?

    private var usesCompactLandscapeLayout: Bool {
        verticalSizeClass == .compact && !dynamicTypeSize.isAccessibilitySize
    }

    private var cardShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: PlacesTheme.Radius.card, style: .continuous)
    }

    var body: some View {
        Group {
            if usesCompactLandscapeLayout {
                compactLandscapeContent
            } else {
                standardContent
            }
        }
        .padding(usesCompactLandscapeLayout ? PlacesTheme.Spacing.small : PlacesTheme.Spacing.medium)
        .frame(maxWidth: Metrics.maximumCardWidth, alignment: .leading)
        .adaptiveFloatingSurface(in: cardShape)
        .sensoryFeedback(.success, trigger: copyFeedbackCount)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.selectedPlaceCard)
        .onChange(of: item.id) { _, _ in
            resetCopyState()
        }
        .onDisappear {
            resetCopyState()
        }
    }

    private var standardContent: some View {
        VStack(alignment: .leading, spacing: PlacesTheme.Spacing.small) {
            AdaptiveStack(
                horizontalAlignment: .leading,
                verticalAlignment: .top,
                spacing: PlacesTheme.Spacing.small
            ) {
                headerSummary
                Spacer(minLength: PlacesTheme.Spacing.xSmall)
                utilityButtons
            }

            openInWikipediaButton
        }
    }

    private var compactLandscapeContent: some View {
        HStack(alignment: .center, spacing: PlacesTheme.Spacing.small) {
            headerSummary
            Spacer(minLength: PlacesTheme.Spacing.xSmall)
            utilityButtons
            openInWikipediaButton
                .fixedSize(horizontal: true, vertical: false)
        }
    }

    private var headerSummary: some View {
        AdaptiveStack(
            horizontalAlignment: .leading,
            verticalAlignment: .top,
            spacing: PlacesTheme.Spacing.small
        ) {
            PlacePinBadge(isUnnamed: item.isUnnamed)

            VStack(alignment: .leading, spacing: PlacesTheme.Spacing.xxSmall) {
                Text(item.title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                if item.isUnnamed {
                    Text(AppStrings.Common.coordinatesOnly)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(Color.unnamedPinAccent)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let subtitle = item.subtitle {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text(item.formattedCoordinates)
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(item.spokenCoordinates)
            }
        }
    }

    private var utilityButtons: some View {
        HStack(spacing: PlacesTheme.Spacing.xxSmall) {
            Button(action: copyCoordinates) {
                Image(systemName: didCopy ? "checkmark" : "doc.on.doc")
                    .font(.body.weight(.medium))
                    .foregroundStyle(didCopy ? Color.accentColor : .primary)
                    .frame(minWidth: PlacesTheme.HitTarget.minimum, minHeight: PlacesTheme.HitTarget.minimum)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(AccessibilityID.copyCoordinatesButton)
            .accessibilityLabel(didCopy ? AppStrings.Common.coordinatesCopied : AppStrings.Common.copyCoordinates)
            .accessibilityInputLabels([AppStrings.Common.copyCoordinates, AppStrings.Accessibility.copyShort])

            if showsCloseButton, let onClose {
                Button(action: onClose) {
                    Image(systemName: "xmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(minWidth: PlacesTheme.HitTarget.minimum, minHeight: PlacesTheme.HitTarget.minimum)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(AccessibilityID.closeSelectedPlaceButton)
                .accessibilityLabel(AppStrings.Map.dismissSelectedLocation)
                .accessibilityInputLabels([AppStrings.Common.close, AppStrings.Accessibility.dismissShort])
            }
        }
    }

    private var openInWikipediaButton: some View {
        Button(action: onOpen) {
            HStack(spacing: PlacesTheme.Spacing.xSmall) {
                if isOpening {
                    ProgressView()
                        .tint(.white)
                        .accessibilityHidden(true)
                } else {
                    Image(systemName: "arrow.up.forward.app")
                        .accessibilityHidden(true)
                }

                Text(AppStrings.Common.openInWikipedia)
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: usesCompactLandscapeLayout ? nil : .infinity)
        }
        .frame(minHeight: PlacesTheme.HitTarget.minimum)
        .adaptiveProminentButtonStyle()
        .controlSize(usesCompactLandscapeLayout ? .regular : .large)
        .disabled(isActionDisabled)
        .accessibilityIdentifier(AccessibilityID.openInWikipediaButton)
        .accessibilityHint(item.accessibilityHint)
    }

    private func copyCoordinates() {
        CoordinateClipboard.copyCoordinates(for: item)
        copyFeedbackCount &+= 1
        copyResetTask?.cancel()

        withAnimation(AccessibleMotion.crossFade(reduceMotion: reduceMotion)) {
            didCopy = true
        }

        copyResetTask = Task {
            try? await Task.sleep(for: Metrics.copyConfirmationDuration)
            guard !Task.isCancelled else {
                return
            }
            withAnimation(AccessibleMotion.crossFade(reduceMotion: reduceMotion)) {
                didCopy = false
            }
        }
    }

    private func resetCopyState() {
        copyResetTask?.cancel()
        copyResetTask = nil
        didCopy = false
    }
}
