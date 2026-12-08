import Foundation

/// Centralized, String-Catalog-ready copy and accessibility strings for ``PlacesApp``.
nonisolated enum AppStrings {
    enum Common {
        static let openInWikipedia = String(localized: "Open in Wikipedia")
        static let copyCoordinates = String(localized: "Copy Coordinates")
        static let coordinatesCopied = String(localized: "Coordinates copied")
        static let coordinatesOnly = String(localized: "Coordinates only")
        static let refresh = String(localized: "Refresh")
        static let customLocation = String(localized: "Custom Location")
        static let close = String(localized: "Close")
    }

    enum PlacesList {
        static let title = String(localized: "Places")
        static let loadingAccessibility = String(localized: "Loading places")
        static let emptyTitle = String(localized: "No Places")
        static let emptyDescription = String(localized: "No locations were returned.")
        static let displayModeList = String(localized: "List")
        static let displayModeMap = String(localized: "Map")
        static let namedPlacesRotor = String(localized: "Named Places")
        static let unnamedLocationsRotor = String(localized: "Unnamed Locations")
    }

    enum Map {
        static let fitAllPlaces = String(localized: "Fit all places")
        static let fitAllShort = String(localized: "Fit all")
        static let dismissSelectedLocation = String(localized: "Dismiss selected location")
        static let showOnMap = String(localized: "Show on Map")
    }

    enum Accessibility {
        static let refreshPlaces = String(localized: "Refresh places")
        static let addShort = String(localized: "Add")
        static let copyShort = String(localized: "Copy")
        static let dismissShort = String(localized: "Dismiss")
        static let selectOnMapHint = String(localized: "Selects this location on the map")
        static let selectLocationHint = String(localized: "Selects this location")

        static func openInWikipedia(title: String) -> String {
            String(localized: "Open \(title) in Wikipedia")
        }

        static func openShort(title: String) -> String {
            String(localized: "Open \(title)")
        }

        static func copiedCoordinatesAnnouncement(title: String) -> String {
            String(localized: "Copied coordinates for \(title)")
        }
    }
}
