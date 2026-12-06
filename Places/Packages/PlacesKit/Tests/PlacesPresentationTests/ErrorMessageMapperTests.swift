import Foundation
import PlacesDomain
import PlacesPresentation
import Testing

@Suite("ErrorMessageMapper")
struct ErrorMessageMapperTests {
    private let mapper = ErrorMessageMapper(locale: Locale(identifier: "en_US_POSIX"))

    @Test(
        "Maps every PlacesLoadError to user-facing error view data and matching alert",
        arguments: [
            (PlacesLoadError.networkUnavailable, "No Connection", "internet connection"),
            (PlacesLoadError.serverError(statusCode: 503), "Server Error", "HTTP 503"),
            (PlacesLoadError.invalidResponse, "Unable to Load Places", "could not be read"),
            (PlacesLoadError.decodingFailed, "Unable to Load Places", "could not be read"),
            (PlacesLoadError.cancelled, "Something Went Wrong", "unexpected error"),
            (PlacesLoadError.unknown, "Something Went Wrong", "unexpected error"),
        ]
    )
    func mapsPlacesLoadErrors(error: PlacesLoadError, expectedTitle: String, messageSnippet: String) {
        let viewData = mapper.errorViewData(for: error)
        #expect(viewData.title == expectedTitle)
        #expect(viewData.message.contains(messageSnippet))
        #expect(viewData.retryActionTitle == "Try Again")
        #expect(viewData.accessibilityDescription == "\(viewData.title). \(viewData.message)")

        let alert = mapper.alert(for: error)
        #expect(alert.title == viewData.title)
        #expect(alert.message == viewData.message)
        #expect(alert.dismissButtonTitle == "OK")
        #expect(alert.id == "\(viewData.title)|\(viewData.message)")
    }

    @Test("Maps PlaceOpenError.cannotOpenApplication with named, unnamed, and blank place names")
    func mapsPlaceOpenCannotOpenApplication() {
        let namedAlert = mapper.alert(for: .cannotOpenApplication, placeName: "  Amsterdam  ")
        #expect(namedAlert.title == "Wikipedia Not Available")
        #expect(namedAlert.message.contains("for Amsterdam."))

        let unnamedAlert = mapper.alert(for: .cannotOpenApplication, placeName: nil)
        #expect(unnamedAlert.title == "Wikipedia Not Available")
        #expect(unnamedAlert.message.contains("for this location."))

        let blankNameAlert = mapper.alert(for: .cannotOpenApplication, placeName: "   ")
        #expect(blankNameAlert.message.contains("for this location."))
    }

    @Test("Maps PlaceOpenError.invalidURL")
    func mapsPlaceOpenInvalidURL() {
        let alert = mapper.alert(for: .invalidURL, placeName: "Amsterdam")
        #expect(alert.title == "Invalid Location")
        #expect(alert.message.contains("valid Wikipedia link"))
    }

    @Test(
        "Maps every LocationSearchError",
        arguments: [
            (LocationSearchError.networkUnavailable, "No Connection", "internet connection"),
            (LocationSearchError.emptyQuery, "Enter a Location", "place name or street address"),
            (LocationSearchError.searchFailed, "Search Unavailable", "Unable to complete"),
            (LocationSearchError.cancelled, "Search Unavailable", "Unable to complete"),
        ]
    )
    func mapsLocationSearchErrors(error: LocationSearchError, expectedTitle: String, messageSnippet: String) {
        let viewData = mapper.errorViewData(for: error)
        #expect(viewData.title == expectedTitle)
        #expect(viewData.message.contains(messageSnippet))
        #expect(viewData.accessibilityDescription == "\(viewData.title). \(viewData.message)")
    }

    @Test(
        "Maps CoordinateFieldError for latitude including formatted bounds",
        arguments: [
            (CoordinateFieldError.empty, "Enter a latitude."),
            (CoordinateFieldError.invalidNumber, "Enter a valid number for latitude."),
            (CoordinateFieldError.outOfRange(min: -90, max: 90), "Latitude must be between -90 and 90."),
            (CoordinateFieldError.outOfRange(min: -45.5, max: 45.5), "Latitude must be between -45.5 and 45.5."),
        ]
    )
    func mapsLatitudeFieldErrors(error: CoordinateFieldError, expected: String) {
        #expect(mapper.latitudeErrorMessage(for: error) == expected)
    }

    @Test(
        "Maps CoordinateFieldError for longitude including formatted bounds",
        arguments: [
            (CoordinateFieldError.empty, "Enter a longitude."),
            (CoordinateFieldError.invalidNumber, "Enter a valid number for longitude."),
            (CoordinateFieldError.outOfRange(min: -180, max: 180), "Longitude must be between -180 and 180."),
        ]
    )
    func mapsLongitudeFieldErrors(error: CoordinateFieldError, expected: String) {
        #expect(mapper.longitudeErrorMessage(for: error) == expected)
    }
}
