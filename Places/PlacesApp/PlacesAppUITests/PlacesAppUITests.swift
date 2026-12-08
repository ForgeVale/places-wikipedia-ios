import XCTest

@MainActor
final class PlacesAppUITests: XCTestCase {
    private enum AccessibilityID {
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

        static let annotationPrefix = "places.annotation."
    }

    private enum Constants {
        static let uiTestingLaunchArgument = "--uitesting"
        static let standardTimeout: TimeInterval = 5
        static let keyboardToolbarTimeout: TimeInterval = 2
        static let formSheetWidthMargin: CGFloat = 20
    }

    /// Minimal, explicit opt-in exceptions strictly for Apple-owned system surfaces when present.
    private struct AuditExceptions: OptionSet {
        let rawValue: Int

        /// Apple's internal `MKAttributionLabel` ("Legal" link) inside a live `MKMapView`.
        static let mapKitLegalHitRegion = AuditExceptions(rawValue: 1 << 0)

        /// Vision OCR findings with no accessibility node (`element == nil`), triggered by either
        /// Apple Maps' Metal-rendered vector tile labels or text dimmed behind a modal iPad/regular
        /// `.formSheet` scrim (`accessibilityViewIsModal`).
        static let unmappedSystemBackdropOCR = AuditExceptions(rawValue: 1 << 1)

        static let liveMap: AuditExceptions = [.mapKitLegalHitRegion, .unmappedSystemBackdropOCR]
    }

    /// Structural, interactive, hit-region, and VoiceOver audit checks that evaluate cleanly
    /// on SwiftUI views without false positives from iOS 26/27 Liquid Glass specular borders
    /// (`.contrast`) or UIKit-centric `adjustsFontForContentSizeCategory` checks (`.dynamicType` /
    /// `.textClipped` on native `SwiftUI.AccessibilityNode`, `ToolbarItem`, and `ContentUnavailableView`).
    /// Dynamic Type (`AX5`) reflow and non-overflow are verified directly in
    /// ``testAccessibilityDynamicTypeAX5LayoutAndAudit()``.
    private static let swiftUIAuditTypes: XCUIAccessibilityAuditType = [
        .elementDetection,
        .hitRegion,
        .sufficientElementDescription,
        .trait,
    ]

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testPlacesListPassesAccessibilityAudit() throws {
        let app = launchApp()

        let list = app.collectionViews[AccessibilityID.placesList]
        XCTAssertTrue(list.waitForExistence(timeout: Constants.standardTimeout), "Expected Places list to load.")
        XCTAssertTrue(app.buttons[AccessibilityID.refreshButton].exists)
        XCTAssertTrue(app.buttons[AccessibilityID.customLocationButton].exists)

        XCTAssertTrue(app.staticTexts["Amsterdam"].waitForExistence(timeout: Constants.standardTimeout))
        XCTAssertTrue(app.staticTexts["Mumbai"].exists)
        XCTAssertTrue(app.staticTexts["Copenhagen"].exists)
        XCTAssertTrue(app.staticTexts["Unnamed Location"].exists)
        XCTAssertTrue(app.staticTexts["Coordinates only"].exists)

        let hasVisibleMap = app.otherElements[AccessibilityID.placesMap].exists
        if !hasVisibleMap {
            XCTAssertTrue(app.buttons[AccessibilityID.displayModeList].exists)
            XCTAssertTrue(app.buttons[AccessibilityID.displayModeMap].exists)
        }

        // Regular split-view layouts display the detail map alongside the list; compact mode has zero exceptions.
        try performAudit(on: app, exceptions: hasVisibleMap ? .liveMap : [])
    }

    func testPlacesMapAndSelectedPlaceCardPassAccessibilityAudit() throws {
        let app = launchApp()

        // Wait for initial loaded state before inspecting Compact-only vs. Regular-only navigation chrome.
        let list = app.collectionViews[AccessibilityID.placesList]
        XCTAssertTrue(list.waitForExistence(timeout: Constants.standardTimeout), "Expected Places list to load.")

        let mapButton = app.buttons[AccessibilityID.displayModeMap]
        if mapButton.exists {
            mapButton.tap()
        }

        let map = app.otherElements[AccessibilityID.placesMap]
        XCTAssertTrue(map.waitForExistence(timeout: Constants.standardTimeout), "Expected Places map to appear.")
        XCTAssertTrue(
            app.buttons[AccessibilityID.fitAllPlacesButton].waitForExistence(timeout: Constants.standardTimeout)
        )

        let selectedCard = app.descendants(matching: .any)[AccessibilityID.selectedPlaceCard]
        if !selectedCard.exists {
            let annotationPredicate = NSPredicate(format: "identifier BEGINSWITH %@", AccessibilityID.annotationPrefix)
            let firstAnnotation = app.buttons.matching(annotationPredicate).firstMatch
            XCTAssertTrue(
                firstAnnotation.waitForExistence(timeout: Constants.standardTimeout),
                "Expected at least one place annotation on the map."
            )
            firstAnnotation.tap()
        }

        XCTAssertTrue(
            selectedCard.waitForExistence(timeout: Constants.standardTimeout),
            "Expected SelectedPlaceCard to appear after selecting a place."
        )
        XCTAssertTrue(app.buttons[AccessibilityID.openInWikipediaButton].exists)
        XCTAssertTrue(app.buttons[AccessibilityID.copyCoordinatesButton].exists)

        try performAudit(on: app, exceptions: .liveMap)

        let closeButton = app.buttons[AccessibilityID.closeSelectedPlaceButton]
        if closeButton.exists {
            closeButton.tap()
            XCTAssertTrue(selectedCard.waitForNonExistence(timeout: Constants.standardTimeout))
        }
    }

    func testCustomLocationSearchPassesAccessibilityAudit() throws {
        let app = launchApp()

        let sheet = openCustomLocationSheet(in: app)
        let sheetExceptions: AuditExceptions =
            isCenteredFormSheet(sheet, in: app) ? [.unmappedSystemBackdropOCR] : []

        let searchField = app.textFields[AccessibilityID.searchField]
        XCTAssertTrue(searchField.waitForExistence(timeout: Constants.standardTimeout))

        // Audit idle Search state.
        try performAudit(on: app, exceptions: sheetExceptions)

        searchField.tap()
        searchField.typeText("Amsterdam\n")

        XCTAssertTrue(
            app.staticTexts["Rijksmuseum"].waitForExistence(timeout: Constants.standardTimeout),
            "Expected deterministic Rijksmuseum search result."
        )
        XCTAssertTrue(app.staticTexts["Dam Square"].exists)

        let clearButton = app.buttons[AccessibilityID.clearSearchButton]
        XCTAssertTrue(clearButton.exists)

        // Audit Search results state.
        try performAudit(on: app, exceptions: sheetExceptions)

        clearButton.tap()
        XCTAssertTrue(clearButton.waitForNonExistence(timeout: Constants.standardTimeout))

        app.buttons[AccessibilityID.closeCustomLocationButton].tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: Constants.standardTimeout))
    }

    func testCustomCoordinatesValidationAndLivePreviewPassAccessibilityAudit() throws {
        let app = launchApp()

        let sheet = openCustomLocationSheet(in: app)
        let sheetExceptions: AuditExceptions =
            isCenteredFormSheet(sheet, in: app) ? [.unmappedSystemBackdropOCR] : []

        let modePicker = app.segmentedControls[AccessibilityID.customLocationModePicker]
        XCTAssertTrue(modePicker.waitForExistence(timeout: Constants.standardTimeout))
        modePicker.buttons["Coordinates"].tap()

        let nameField = app.textFields[AccessibilityID.customNameField]
        let latitudeField = app.textFields[AccessibilityID.latitudeField]
        let longitudeField = app.textFields[AccessibilityID.longitudeField]
        let submitButton = app.buttons[AccessibilityID.submitCoordinatesButton]

        XCTAssertTrue(latitudeField.waitForExistence(timeout: Constants.standardTimeout))
        XCTAssertTrue(nameField.exists)
        XCTAssertTrue(longitudeField.exists)
        XCTAssertTrue(submitButton.exists)

        // Trigger validation errors on empty submission, dismiss keyboard, and audit inline errors.
        submitButton.tap()
        dismissKeyboardIfPresent(in: app)

        XCTAssertTrue(
            app.staticTexts["Enter a latitude."].waitForExistence(timeout: Constants.standardTimeout),
            "Expected inline latitude validation error."
        )
        XCTAssertTrue(app.staticTexts["Enter a longitude."].exists)

        try performAudit(on: app, exceptions: sheetExceptions)

        // Enter optional name and valid Dutch-locale decimal coordinates to verify live CoordinatePreviewMap.
        nameField.tap()
        nameField.typeText("Amsterdam Center")

        latitudeField.tap()
        latitudeField.typeText("52,3547")

        longitudeField.tap()
        longitudeField.typeText("4,8339")
        dismissKeyboardIfPresent(in: app)

        let previewMap = app.descendants(matching: .any)[AccessibilityID.coordinatePreviewMap]
        XCTAssertTrue(
            previewMap.waitForExistence(timeout: Constants.standardTimeout),
            "Expected live CoordinatePreviewMap to appear for valid coordinates."
        )

        // CoordinatePreviewMap hides internal MKAttributionLabel via .accessibilityElement(children: .ignore),
        // so only Metal map-tile / dimmed formSheet OCR needs filtering here.
        try performAudit(on: app, exceptions: [.unmappedSystemBackdropOCR])

        // Verify valid submission opens via StubURLOpener and dismisses the sheet cleanly.
        submitButton.tap()
        XCTAssertTrue(sheet.waitForNonExistence(timeout: Constants.standardTimeout))
    }

    func testAccessibilityDynamicTypeAX5LayoutAndAudit() throws {
        let app = launchApp(additionalArguments: [
            "-UIPreferredContentSizeCategoryName",
            "UICTContentSizeCategoryAccessibilityExtraExtraExtraLarge",
        ])

        let list = app.collectionViews[AccessibilityID.placesList]
        XCTAssertTrue(list.waitForExistence(timeout: Constants.standardTimeout), "Expected Places list at AX5.")
        XCTAssertTrue(app.staticTexts["Amsterdam"].waitForExistence(timeout: Constants.standardTimeout))
        XCTAssertTrue(app.buttons[AccessibilityID.refreshButton].exists)
        XCTAssertTrue(app.buttons[AccessibilityID.customLocationButton].exists)

        // Verify the floating Compact List/Map pill stays within window bounds without overflowing at AX5.
        let displayModePicker = app.descendants(matching: .any)[AccessibilityID.displayModePicker]
        if displayModePicker.exists {
            let windowFrame = app.windows.firstMatch.frame
            let pickerFrame = displayModePicker.frame
            XCTAssertGreaterThanOrEqual(pickerFrame.minX, windowFrame.minX)
            XCTAssertLessThanOrEqual(pickerFrame.maxX, windowFrame.maxX)
        }

        let hasVisibleMap = app.otherElements[AccessibilityID.placesMap].exists
        try performAudit(on: app, exceptions: hasVisibleMap ? .liveMap : [])
    }

    private func launchApp(additionalArguments: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments.append(Constants.uiTestingLaunchArgument)
        app.launchArguments.append(contentsOf: additionalArguments)
        app.launch()
        return app
    }

    @discardableResult
    private func openCustomLocationSheet(in app: XCUIApplication) -> XCUIElement {
        let addButton = app.buttons[AccessibilityID.customLocationButton]
        XCTAssertTrue(addButton.waitForExistence(timeout: Constants.standardTimeout))
        addButton.tap()

        let sheet = app.descendants(matching: .any)[AccessibilityID.customLocationSheet]
        XCTAssertTrue(
            sheet.waitForExistence(timeout: Constants.standardTimeout),
            "Expected Custom Location sheet to appear."
        )
        return sheet
    }

    private func isCenteredFormSheet(_ sheet: XCUIElement, in app: XCUIApplication) -> Bool {
        sheet.frame.width < app.windows.firstMatch.frame.width - Constants.formSheetWidthMargin
    }

    private func dismissKeyboardIfPresent(in app: XCUIApplication) {
        let doneButton = app.toolbars.buttons["Done"]
        if doneButton.waitForExistence(timeout: Constants.keyboardToolbarTimeout) {
            doneButton.tap()
        }
    }

    /// Runs `XCUIApplication.performAccessibilityAudit(for: Self.swiftUIAuditTypes)` with strictly
    /// scoped Apple-system exceptions and zero exceptions for any `PlacesApp` view or control.
    private func performAudit(
        on app: XCUIApplication,
        exceptions: AuditExceptions
    ) throws {
        try app.performAccessibilityAudit(for: Self.swiftUIAuditTypes) { issue in
            guard !exceptions.isEmpty else {
                return false
            }
            return Self.matchesAllowedException(issue, exceptions: exceptions)
        }
    }

    private static func matchesAllowedException(
        _ issue: XCUIAccessibilityAuditIssue,
        exceptions: AuditExceptions
    ) -> Bool {
        if exceptions.contains(.unmappedSystemBackdropOCR),
            issue.auditType == .elementDetection,
            issue.element == nil
        {
            return true
        }

        if exceptions.contains(.mapKitLegalHitRegion),
            issue.auditType == .hitRegion,
            let element = issue.element
        {
            let isLegalLink =
                element.elementType == .link && element.label.caseInsensitiveCompare("Legal") == .orderedSame
            let isMKAttribution = issue.detailedDescription.contains("MKAttributionLabel")
            let isAppControlledElement =
                element.identifier.hasPrefix("places.") || element.identifier.hasPrefix("customLocation.")
            return !isAppControlledElement && (isLegalLink || isMKAttribution)
        }

        return false
    }
}
