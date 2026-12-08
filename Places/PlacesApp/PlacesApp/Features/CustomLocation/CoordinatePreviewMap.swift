import CoreLocation
import MapKit
import PlacesDomain
import PlacesPresentation
import SwiftUI

/// Live coordinate preview map backed directly by ``CoordinateParser`` with VoiceOver-safe summarization.
struct CoordinatePreviewMap: View {
    private enum Metrics {
        static let mapHeight: CGFloat = 160
        static let pinSize: CGFloat = 30
        static let pinBorderWidth: CGFloat = 2
        static let pinShadowRadius: CGFloat = 5
        static let pinShadowYOffset: CGFloat = 2
        static let pinShadowOpacity: Double = 0.24
        static let pillHorizontalPadding: CGFloat = 12
        static let pillVerticalPadding: CGFloat = 6
        static let placeholderIconOpacity: Double = 0.12
    }

    let latitudeInput: String
    let longitudeInput: String
    let customName: String

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.hingePosture) private var hingePosture

    @ScaledMetric(relativeTo: .body) private var placeholderIconSize = PlacesTheme.IconWell.baseSize
    @State private var cameraPosition: MapCameraPosition

    private let parser = CoordinateParser()
    private let formatter: CoordinateFormatter

    init(
        latitudeInput: String,
        longitudeInput: String,
        customName: String,
        formatter: CoordinateFormatter = CoordinateFormatter()
    ) {
        self.latitudeInput = latitudeInput
        self.longitudeInput = longitudeInput
        self.customName = customName
        self.formatter = formatter

        let initialRegion: MKCoordinateRegion
        if case .success(let coordinate) = CoordinateParser().parse(
            latitude: latitudeInput,
            longitude: longitudeInput
        ) {
            initialRegion = MapRegionCalculator.focusRegion(for: coordinate)
        } else {
            initialRegion = MapRegionCalculator.worldOverviewRegion
        }
        _cameraPosition = State(initialValue: .region(initialRegion))
    }

    private var parsedCoordinate: Coordinate? {
        if case .success(let coordinate) = parser.parse(latitude: latitudeInput, longitude: longitudeInput) {
            return coordinate
        }
        return nil
    }

    private var isUnnamed: Bool {
        customName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var usesCompactBadgePreview: Bool {
        dynamicTypeSize >= .accessibility4
    }

    private var previewShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: PlacesTheme.Radius.medium, style: .continuous)
    }

    private var borderWidth: CGFloat {
        colorSchemeContrast == .increased ? PlacesTheme.Border.highContrast : PlacesTheme.Border.hairline
    }

    var body: some View {
        Group {
            if let coordinate = parsedCoordinate {
                validPreview(for: coordinate)
            } else {
                placeholderBanner
            }
        }
        .onChange(of: parsedCoordinate) { oldCoordinate, newCoordinate in
            guard let newCoordinate else {
                return
            }
            updateCamera(to: newCoordinate, animated: oldCoordinate != nil)
        }
    }

    @ViewBuilder
    private func validPreview(for coordinate: Coordinate) -> some View {
        let displayText = formatter.displayString(for: coordinate)
        let spokenText = formatter.accessibilityString(for: coordinate)

        Group {
            if usesCompactBadgePreview {
                compactBadgePreview(displayText: displayText)
            } else {
                interactiveFreeMapPreview(for: coordinate, displayText: displayText)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(AppStrings.CustomLocation.mapPreviewAccessibility(spokenCoordinates: spokenText))
        .accessibilityIdentifier(AccessibilityID.coordinatePreviewMap)
    }

    private func interactiveFreeMapPreview(for coordinate: Coordinate, displayText: String) -> some View {
        let mapCoordinate = CLLocationCoordinate2D(
            latitude: coordinate.latitude,
            longitude: coordinate.longitude
        )

        return Map(position: $cameraPosition, interactionModes: []) {
            Annotation("", coordinate: mapCoordinate, anchor: .center) {
                previewPin
            }
            .annotationTitles(.hidden)
        }
        .mapStyle(.standard(elevation: .realistic))
        .frame(height: Metrics.mapHeight)
        .accessibilityIgnoresInvertColors(true)
        .overlay(alignment: .topLeading) {
            Text(displayText)
                .font(.caption.monospacedDigit().weight(.medium))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, Metrics.pillHorizontalPadding)
                .padding(.vertical, Metrics.pillVerticalPadding)
                .adaptiveFloatingSurface(in: Capsule())
                .padding(PlacesTheme.Spacing.small)
        }
        .clipShape(previewShape)
        .overlay {
            previewShape.strokeBorder(Color.hairlineBorder, lineWidth: borderWidth)
        }
    }

    private func compactBadgePreview(displayText: String) -> some View {
        AdaptiveStack(
            horizontalAlignment: .leading,
            verticalAlignment: .center,
            spacing: PlacesTheme.Spacing.small
        ) {
            PlacePinBadge(isUnnamed: isUnnamed)

            Text(displayText)
                .font(.footnote.monospacedDigit().weight(.medium))
                .foregroundStyle(.primary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(PlacesTheme.Spacing.medium)
        .background(Color.surfaceCard, in: previewShape)
        .overlay {
            previewShape.strokeBorder(Color.hairlineBorder, lineWidth: borderWidth)
        }
    }

    private var previewPin: some View {
        let accentColor: Color = isUnnamed ? .unnamedPinAccent : .accentColor
        let symbolName = isUnnamed ? "scope" : "mappin"

        return ZStack {
            Circle()
                .fill(accentColor)
                .frame(width: Metrics.pinSize, height: Metrics.pinSize)
                .overlay {
                    Circle()
                        .strokeBorder(.white, lineWidth: Metrics.pinBorderWidth)
                }
                .shadow(
                    color: .black.opacity(Metrics.pinShadowOpacity),
                    radius: Metrics.pinShadowRadius,
                    y: Metrics.pinShadowYOffset
                )

            Image(systemName: symbolName)
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white)
        }
        .accessibilityHidden(true)
    }

    private var placeholderBanner: some View {
        AdaptiveStack(
            horizontalAlignment: .leading,
            verticalAlignment: .center,
            spacing: PlacesTheme.Spacing.small
        ) {
            Image(systemName: "map")
                .font(.callout.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: placeholderIconSize, height: placeholderIconSize)
                .background(Color.accentColor.opacity(Metrics.placeholderIconOpacity), in: Circle())
                .accessibilityHidden(true)

            Text(AppStrings.CustomLocation.mapPreviewPlaceholder)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(PlacesTheme.Spacing.medium)
        .background(Color.surfaceCard, in: previewShape)
        .overlay {
            previewShape.strokeBorder(Color.hairlineBorder, lineWidth: borderWidth)
        }
        .accessibilityElement(children: .combine)
    }

    private func updateCamera(to coordinate: Coordinate, animated: Bool) {
        let region = MapRegionCalculator.focusRegion(for: coordinate)
        let animation =
            animated
            ? AccessibleMotion.mapCamera(reduceMotion: reduceMotion, hingePosture: hingePosture)
            : nil
        withAnimation(animation) {
            cameraPosition = .region(region)
        }
    }
}
