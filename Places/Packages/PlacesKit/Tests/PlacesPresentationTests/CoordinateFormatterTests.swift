import Foundation
import PlacesDomain
import PlacesPresentation
import Testing

@Suite("CoordinateFormatter")
struct CoordinateFormatterTests {
    private let posixLocale = Locale(identifier: "en_US_POSIX")

    @Test(
        "Formats display strings across all hemispheres and equator/prime meridian",
        arguments: [
            (52.3547498, 4.8339215, "52.3547° N, 4.8339° E"),
            (40.4380638, -3.7495758, "40.4381° N, 3.7496° W"),
            (-33.8688, 151.2093, "33.8688° S, 151.2093° E"),
            (-22.9068, -43.1729, "22.9068° S, 43.1729° W"),
            (0.0, 0.0, "0.0000° N, 0.0000° E"),
        ]
    )
    func displayStringAcrossHemispheres(latitude: Double, longitude: Double, expected: String) throws {
        let formatter = CoordinateFormatter(locale: posixLocale)
        let coordinate = try Coordinate(latitude: latitude, longitude: longitude)

        #expect(formatter.displayString(for: coordinate) == expected)
    }

    @Test(
        "Formats VoiceOver accessibility strings with spoken directions and no minus signs",
        arguments: [
            (
                52.3547498, 4.8339215,
                "Latitude 52.3547 degrees North, longitude 4.8339 degrees East"
            ),
            (
                40.4380638, -3.7495758,
                "Latitude 40.4381 degrees North, longitude 3.7496 degrees West"
            ),
            (
                -33.8688, 151.2093,
                "Latitude 33.8688 degrees South, longitude 151.2093 degrees East"
            ),
            (
                -22.9068, -43.1729,
                "Latitude 22.9068 degrees South, longitude 43.1729 degrees West"
            ),
            (
                0.0, 0.0,
                "Latitude 0.0000 degrees North, longitude 0.0000 degrees East"
            ),
        ]
    )
    func accessibilityStringAcrossHemispheres(latitude: Double, longitude: Double, expected: String) throws {
        let formatter = CoordinateFormatter(locale: posixLocale)
        let coordinate = try Coordinate(latitude: latitude, longitude: longitude)

        let spoken = formatter.accessibilityString(for: coordinate)
        #expect(spoken == expected)
        #expect(!spoken.contains("-"))
    }

    @Test("Respects custom fractionDigits and clamps negative counts to zero")
    func customFractionDigits() throws {
        let coordinate = try Coordinate(latitude: 52.3547498, longitude: 4.8339215)

        let twoDigits = CoordinateFormatter(locale: posixLocale, fractionDigits: 2)
        #expect(twoDigits.displayString(for: coordinate) == "52.35° N, 4.83° E")

        let clamped = CoordinateFormatter(locale: posixLocale, fractionDigits: -3)
        #expect(clamped.displayString(for: coordinate) == "52° N, 5° E")
    }

    @Test("Respects injected locale decimal separator")
    func respectsInjectedLocale() throws {
        let formatter = CoordinateFormatter(locale: Locale(identifier: "nl_NL"), fractionDigits: 2)
        let coordinate = try Coordinate(latitude: 52.35, longitude: 4.83)

        #expect(formatter.displayString(for: coordinate) == "52,35° N, 4,83° E")
    }
}
