import PlacesPresentation
import SwiftUI

/// Pure, ViewModel-free row representing a ``PlaceViewData`` item across lists and search results.
struct PlaceRowView: View {
    let item: PlaceViewData
    let isOpening: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.title)
                        .font(.headline)
                        .foregroundStyle(item.isUnnamed ? .secondary : .primary)

                    if let subtitle = item.subtitle {
                        Text(subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Text(item.formattedCoordinates)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                if isOpening {
                    ProgressView()
                        .accessibilityHidden(true)
                }
            }
            .contentShape(Rectangle())
        }
        .tint(.primary)
        .accessibilityLabel(item.accessibilityLabel)
        .accessibilityHint(item.accessibilityHint)
    }
}
