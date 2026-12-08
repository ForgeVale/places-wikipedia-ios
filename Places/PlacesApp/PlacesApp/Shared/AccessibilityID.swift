/// Stable accessibility identifiers shared across views and UI automation audits.
nonisolated enum AccessibilityID {
    static let placesList = "places.list"
    static let placesMap = "places.map"
    static let displayModePicker = "places.displayModePicker"
    static let displayModeList = "places.displayMode.list"
    static let displayModeMap = "places.displayMode.map"

    static let refreshButton = "places.refreshButton"
    static let customLocationButton = "places.customLocationButton"
    static let fitAllPlacesButton = "places.fitAllButton"

    static let selectedPlaceCard = "places.selectedPlaceCard"
    static let openInWikipediaButton = "places.openInWikipediaButton"
    static let copyCoordinatesButton = "places.copyCoordinatesButton"
    static let closeSelectedPlaceButton = "places.closeSelectedPlaceButton"

    static let customLocationSheet = "customLocation.sheet"
    static let customLocationModePicker = "customLocation.modePicker"
    static let closeCustomLocationButton = "customLocation.closeButton"

    static let searchField = "customLocation.searchField"
    static let clearSearchButton = "customLocation.clearSearchButton"

    static let customNameField = "customLocation.nameField"
    static let latitudeField = "customLocation.latitudeField"
    static let longitudeField = "customLocation.longitudeField"
    static let coordinatePreviewMap = "customLocation.coordinatePreviewMap"
    static let submitCoordinatesButton = "customLocation.submitCoordinatesButton"

    static func placeRow(id: String) -> String {
        "places.row.\(id)"
    }

    static func placeAnnotation(id: String) -> String {
        "places.annotation.\(id)"
    }

    static func quickOpenButton(id: String) -> String {
        "places.quickOpen.\(id)"
    }
}
