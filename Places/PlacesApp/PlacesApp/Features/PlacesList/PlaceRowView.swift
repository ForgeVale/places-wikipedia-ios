import PlacesPresentation
import SwiftUI

/// Defines how tapping a ``PlaceRowView`` behaves in compact vs. split-view layouts.
enum PlaceRowInteractionMode {
    case directOpen
    case selectAndQuickOpen(isSelected: Bool, onSelect: () -> Void)
}

/// Accessible row representing a ``PlaceViewData`` item across lists, split sidebars, and search results.
struct PlaceRowView: View {
    let item: PlaceViewData
    let isOpening: Bool
    let interactionMode: PlaceRowInteractionMode
    let onShowOnMap: (() -> Void)?
    let onOpen: () -> Void

    @State private var copyFeedbackCount = 0

    init(
        item: PlaceViewData,
        isOpening: Bool,
        interactionMode: PlaceRowInteractionMode = .directOpen,
        onShowOnMap: (() -> Void)? = nil,
        onOpen: @escaping () -> Void
    ) {
        self.item = item
        self.isOpening = isOpening
        self.interactionMode = interactionMode
        self.onShowOnMap = onShowOnMap
        self.onOpen = onOpen
    }

    var body: some View {
        rowContent
            .padding(.vertical, PlacesTheme.Spacing.xxSmall)
            .sensoryFeedback(.success, trigger: copyFeedbackCount)
    }

    @ViewBuilder
    private var rowContent: some View {
        switch interactionMode {
        case .directOpen:
            directOpenRow
        case .selectAndQuickOpen(let isSelected, let onSelect):
            splitSelectionRow(isSelected: isSelected, onSelect: onSelect)
        }
    }

    private var directOpenRow: some View {
        Button(action: onOpen) {
            AdaptiveStack(
                horizontalAlignment: .leading,
                verticalAlignment: .center,
                spacing: PlacesTheme.Spacing.small
            ) {
                PlacePinBadge(isUnnamed: item.isUnnamed)
                detailsStack(showsSelectedIndicator: false)
                Spacer(minLength: PlacesTheme.Spacing.xSmall)
                trailingOpenIndicator
            }
            .contentShape(Rectangle())
        }
        .tint(.primary)
        .accessibilityIdentifier(AccessibilityID.placeRow(id: item.id))
        .accessibilityLabel(item.accessibilityLabel)
        .accessibilityHint(item.accessibilityHint)
        .accessibilityInputLabels([item.title])
        .accessibilityAction(named: AppStrings.Common.openInWikipedia, onOpen)
        .accessibilityAction(named: AppStrings.Common.copyCoordinates, copyCoordinates)
        .modifier(OptionalShowOnMapActionModifier(onShowOnMap: onShowOnMap))
    }

    private func splitSelectionRow(isSelected: Bool, onSelect: @escaping () -> Void) -> some View {
        HStack(alignment: .center, spacing: PlacesTheme.Spacing.xSmall) {
            Button(action: onSelect) {
                AdaptiveStack(
                    horizontalAlignment: .leading,
                    verticalAlignment: .center,
                    spacing: PlacesTheme.Spacing.small
                ) {
                    PlacePinBadge(isUnnamed: item.isUnnamed)
                    detailsStack(showsSelectedIndicator: isSelected)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .tint(.primary)
            .accessibilityIdentifier(AccessibilityID.placeRow(id: item.id))
            .accessibilityLabel(item.accessibilityLabel)
            .accessibilityHint(AppStrings.Accessibility.selectOnMapHint)
            .accessibilityInputLabels([item.title])
            .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            .accessibilityAction(named: AppStrings.Common.openInWikipedia, onOpen)
            .accessibilityAction(named: AppStrings.Common.copyCoordinates, copyCoordinates)

            Button(action: onOpen) {
                Group {
                    if isOpening {
                        ProgressView()
                    } else {
                        Image(systemName: "arrow.up.forward.app")
                            .font(.body.weight(.medium))
                            .foregroundStyle(Color.accentColor)
                    }
                }
                .frame(minWidth: PlacesTheme.HitTarget.minimum, minHeight: PlacesTheme.HitTarget.minimum)
                .contentShape(Rectangle())
            }
            .buttonStyle(.borderless)
            .disabled(isOpening)
            .accessibilityIdentifier(AccessibilityID.quickOpenButton(id: item.id))
            .accessibilityLabel(AppStrings.Accessibility.openInWikipedia(title: item.title))
            .accessibilityInputLabels([AppStrings.Accessibility.openShort(title: item.title)])
        }
    }

    private func detailsStack(showsSelectedIndicator: Bool) -> some View {
        VStack(alignment: .leading, spacing: PlacesTheme.Spacing.xxSmall) {
            HStack(alignment: .firstTextBaseline, spacing: PlacesTheme.Spacing.xxSmall) {
                Text(item.title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)

                if showsSelectedIndicator {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Color.accentColor)
                        .accessibilityHidden(true)
                }
            }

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
        }
    }

    @ViewBuilder
    private var trailingOpenIndicator: some View {
        if isOpening {
            ProgressView()
                .accessibilityHidden(true)
        } else {
            Image(systemName: "arrow.up.forward.app")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
        }
    }

    private func copyCoordinates() {
        CoordinateClipboard.copyCoordinates(for: item)
        copyFeedbackCount &+= 1
    }
}

private struct OptionalShowOnMapActionModifier: ViewModifier {
    let onShowOnMap: (() -> Void)?

    func body(content: Content) -> some View {
        if let onShowOnMap {
            content.accessibilityAction(named: AppStrings.Map.showOnMap, onShowOnMap)
        } else {
            content
        }
    }
}
