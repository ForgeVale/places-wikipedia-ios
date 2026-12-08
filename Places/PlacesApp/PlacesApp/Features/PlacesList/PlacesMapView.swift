import CoreLocation
import MapKit
import PlacesDomain
import PlacesPresentation
import SwiftUI

/// Interactive SwiftUI Map showing loaded places, custom accessible annotations, and floating glass overlays.
struct PlacesMapView: View {
    private enum Metrics {
        static let pinBaseSize: CGFloat = 34
        static let selectedScale: CGFloat = 1.18
        static let pinBorderWidth: CGFloat = 2.5
        static let pinShadowRadius: CGFloat = 6
        static let pinShadowYOffset: CGFloat = 3
        static let pinShadowOpacity: Double = 0.25
        static let controlIconMinSize: CGFloat = 24
    }

    let items: [PlaceViewData]
    @Binding var selectedPlaceID: String?
    let openingPlaceID: String?
    let showsCloseButtonOnCard: Bool
    let onOpen: (PlaceViewData) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.hingePosture) private var hingePosture

    @State private var cameraPosition: MapCameraPosition = .region(MapRegionCalculator.worldOverviewRegion)
    @State private var hasInitializedCamera = false

    private var selectedItem: PlaceViewData? {
        items.first { $0.id == selectedPlaceID }
    }

    var body: some View {
        Map(position: $cameraPosition) {
            ForEach(items) { item in
                Annotation(
                    item.title,
                    coordinate: coordinate(for: item),
                    anchor: .center
                ) {
                    annotationButton(for: item)
                }
                .annotationTitles(.hidden)
            }
        }
        .mapStyle(.standard(elevation: .realistic))
        .accessibilityIgnoresInvertColors(true)
        .accessibilityIdentifier(AccessibilityID.placesMap)
        .overlay(alignment: .topTrailing) {
            if !items.isEmpty {
                fitAllControl
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let selectedItem {
                selectedCardContainer(for: selectedItem)
            }
        }
        .onAppear {
            initializeCameraIfNeeded()
        }
        .onChange(of: selectedPlaceID) { _, newID in
            guard let newID, let item = items.first(where: { $0.id == newID }) else {
                return
            }
            focusCamera(on: item.place.coordinate, animated: true)
        }
        .onChange(of: items) { oldItems, newItems in
            handleItemsChange(from: oldItems, to: newItems)
        }
    }

    private func annotationButton(for item: PlaceViewData) -> some View {
        let isSelected = item.id == selectedPlaceID
        let accentColor: Color = item.isUnnamed ? .unnamedPinAccent : .accentColor
        let symbolName = item.isUnnamed ? "scope" : "mappin"

        return Button {
            selectPlace(item)
        } label: {
            ZStack {
                Circle()
                    .fill(accentColor)
                    .frame(width: Metrics.pinBaseSize, height: Metrics.pinBaseSize)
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
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .accessibilityHidden(true)
            }
            .scaleEffect(isSelected ? Metrics.selectedScale : 1)
            .animation(AccessibleMotion.spring(reduceMotion: reduceMotion), value: isSelected)
            .frame(minWidth: PlacesTheme.HitTarget.minimum, minHeight: PlacesTheme.HitTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(AccessibilityID.placeAnnotation(id: item.id))
        .accessibilityLabel(item.accessibilityLabel)
        .accessibilityHint(AppStrings.Accessibility.selectLocationHint)
        .accessibilityInputLabels([item.title])
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var fitAllControl: some View {
        AdaptiveGlassGroup {
            Button(action: fitAllPlaces) {
                Image(systemName: "globe.europe.africa")
                    .font(.body.weight(.semibold))
                    .frame(minWidth: Metrics.controlIconMinSize, minHeight: Metrics.controlIconMinSize)
            }
            .frame(minWidth: PlacesTheme.HitTarget.minimum, minHeight: PlacesTheme.HitTarget.minimum)
            .adaptiveGlassButtonStyle()
            .accessibilityIdentifier(AccessibilityID.fitAllPlacesButton)
            .accessibilityLabel(AppStrings.Map.fitAllPlaces)
            .accessibilityInputLabels([AppStrings.Map.fitAllPlaces, AppStrings.Map.fitAllShort])
        }
        .padding(.top, PlacesTheme.Spacing.small)
        .padding(.trailing, PlacesTheme.Spacing.medium)
    }

    private func selectedCardContainer(for item: PlaceViewData) -> some View {
        SelectedPlaceCard(
            item: item,
            isOpening: openingPlaceID == item.id,
            isActionDisabled: openingPlaceID != nil,
            showsCloseButton: showsCloseButtonOnCard,
            onOpen: { onOpen(item) },
            onClose: showsCloseButtonOnCard ? { dismissSelection() } : nil
        )
        .frame(maxWidth: .infinity, alignment: hingePosture == .partiallyOpen ? .trailing : .center)
        .padding(.horizontal, PlacesTheme.Spacing.medium)
        .padding(.bottom, PlacesTheme.Spacing.small)
        .transition(.opacity)
    }

    private func selectPlace(_ item: PlaceViewData) {
        if selectedPlaceID == item.id {
            focusCamera(on: item.place.coordinate, animated: true)
            return
        }

        withAnimation(AccessibleMotion.crossFade(reduceMotion: reduceMotion)) {
            selectedPlaceID = item.id
        }
    }

    private func dismissSelection() {
        withAnimation(AccessibleMotion.crossFade(reduceMotion: reduceMotion)) {
            selectedPlaceID = nil
        }
    }

    private func initializeCameraIfNeeded() {
        guard !hasInitializedCamera else {
            return
        }
        hasInitializedCamera = true

        if let selectedItem {
            focusCamera(on: selectedItem.place.coordinate, animated: false)
        } else if !items.isEmpty {
            updateCamera(to: MapRegionCalculator.fittingRegion(for: items.map(\.place.coordinate)), animated: false)
        } else {
            updateCamera(to: MapRegionCalculator.worldOverviewRegion, animated: false)
        }
    }

    private func handleItemsChange(from oldItems: [PlaceViewData], to newItems: [PlaceViewData]) {
        guard hasInitializedCamera else {
            return
        }
        if newItems.isEmpty {
            updateCamera(to: MapRegionCalculator.worldOverviewRegion, animated: true)
        } else if oldItems.isEmpty {
            if let selectedItem {
                focusCamera(on: selectedItem.place.coordinate, animated: true)
            } else {
                let region = MapRegionCalculator.fittingRegion(for: newItems.map(\.place.coordinate))
                updateCamera(to: region, animated: true)
            }
        }
    }

    private func fitAllPlaces() {
        let region = MapRegionCalculator.fittingRegion(for: items.map(\.place.coordinate))
        updateCamera(to: region, animated: true)
    }

    private func focusCamera(on coordinate: Coordinate, animated: Bool) {
        let region = MapRegionCalculator.focusRegion(for: coordinate)
        updateCamera(to: region, animated: animated)
    }

    private func updateCamera(to region: MKCoordinateRegion, animated: Bool) {
        let animation =
            animated
            ? AccessibleMotion.mapCamera(reduceMotion: reduceMotion, hingePosture: hingePosture)
            : nil
        withAnimation(animation) {
            cameraPosition = .region(region)
        }
    }

    private func coordinate(for item: PlaceViewData) -> CLLocationCoordinate2D {
        CLLocationCoordinate2D(
            latitude: item.place.coordinate.latitude,
            longitude: item.place.coordinate.longitude
        )
    }
}
