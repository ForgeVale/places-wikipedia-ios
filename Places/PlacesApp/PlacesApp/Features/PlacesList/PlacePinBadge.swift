import SwiftUI

/// Circular cartographic icon well distinguishing named places from coordinate-only locations.
struct PlacePinBadge: View {
    private enum Metrics {
        static let fillOpacity: Double = 0.14
    }

    let isUnnamed: Bool

    @ScaledMetric(relativeTo: .body) private var iconWellSize = PlacesTheme.IconWell.baseSize

    var body: some View {
        let accentColor: Color = isUnnamed ? .unnamedPinAccent : .accentColor
        let symbolName = isUnnamed ? "scope" : "mappin.and.ellipse"

        Image(systemName: symbolName)
            .font(.callout.weight(.semibold))
            .foregroundStyle(accentColor)
            .frame(width: iconWellSize, height: iconWellSize)
            .background(accentColor.opacity(Metrics.fillOpacity), in: Circle())
            .accessibilityHidden(true)
    }
}
