import PlacesDomain
import Testing

@Suite("CoordinateParser")
struct CoordinateParserTests {
    private let parser = CoordinateParser()

    @Test(
        "Parses valid latitudes with dot, Dutch comma, whitespace, and Unicode minus",
        arguments: [
            ("52.3547498", 52.3547498),
            ("52,3547498", 52.3547498),
            ("  -33.8688  ", -33.8688),
            ("−33,8688", -33.8688),
            ("90", 90.0),
            ("-90", -90.0),
            ("-0.0", 0.0),
        ]
    )
    func validLatitudes(input: String, expected: Double) {
        let result = parser.parseLatitude(input)
        #expect(result == .success(expected))
    }

    @Test(
        "Parses valid longitudes including boundaries",
        arguments: [
            ("4.8339215", 4.8339215),
            ("4,8339215", 4.8339215),
            ("−122,4194", -122.4194),
            ("180", 180.0),
            ("-180", -180.0),
        ]
    )
    func validLongitudes(input: String, expected: Double) {
        let result = parser.parseLongitude(input)
        #expect(result == .success(expected))
    }

    @Test(
        "Rejects empty and whitespace-only strings",
        arguments: ["", "   ", "\n\t"]
    )
    func emptyInputs(input: String) {
        #expect(parser.parseLatitude(input) == .failure(.empty))
        #expect(parser.parseLongitude(input) == .failure(.empty))
    }

    @Test(
        "Rejects malformed numbers and mixed decimal separators",
        arguments: [
            "abc",
            "52.3.4",
            "52,3,4",
            "52,354.7",
            "1.234,5",
            "NaN",
            "inf",
            "-infinity",
            "52°N",
        ]
    )
    func malformedInputs(input: String) {
        #expect(parser.parseLatitude(input) == .failure(.invalidNumber))
        #expect(parser.parseLongitude(input) == .failure(.invalidNumber))
    }

    @Test(
        "Rejects out-of-range latitudes",
        arguments: ["90.1", "-90.1", "180"]
    )
    func outOfRangeLatitude(input: String) {
        #expect(parser.parseLatitude(input) == .failure(.outOfRange(min: -90, max: 90)))
    }

    @Test(
        "Rejects out-of-range longitudes",
        arguments: ["180.1", "-180.1", "360"]
    )
    func outOfRangeLongitude(input: String) {
        #expect(parser.parseLongitude(input) == .failure(.outOfRange(min: -180, max: 180)))
    }

    @Test("Reports only latitude error when longitude is valid")
    func reportsLatitudeOnlyError() {
        let result = parser.parse(latitude: "95", longitude: "4.8339")
        #expect(
            result
                == .failure(
                    CustomCoordinateValidationError(
                        latitudeError: .outOfRange(min: -90, max: 90),
                        longitudeError: nil
                    )
                )
        )
    }

    @Test("Reports only longitude error when latitude is valid")
    func reportsLongitudeOnlyError() {
        let result = parser.parse(latitude: "52.3547", longitude: "invalid")
        #expect(
            result
                == .failure(
                    CustomCoordinateValidationError(
                        latitudeError: nil,
                        longitudeError: .invalidNumber
                    )
                )
        )
    }

    @Test("Reports both latitude and longitude errors simultaneously")
    func reportsDualFieldErrors() {
        let result = parser.parse(latitude: "95", longitude: "")
        #expect(
            result
                == .failure(
                    CustomCoordinateValidationError(
                        latitudeError: .outOfRange(min: -90, max: 90),
                        longitudeError: .empty
                    )
                )
        )
    }

    @Test(
        "Builds valid Coordinate when both fields parse cleanly",
        arguments: [
            ("52,3547498", "4,8339215", 52.3547498, 4.8339215),
            ("-0.0", "-0.0", 0.0, 0.0),
        ]
    )
    func parsesValidPair(
        rawLatitude: String,
        rawLongitude: String,
        expectedLatitude: Double,
        expectedLongitude: Double
    ) throws {
        let result = parser.parse(latitude: rawLatitude, longitude: rawLongitude)
        let expected = try Coordinate(latitude: expectedLatitude, longitude: expectedLongitude)
        #expect(result == .success(expected))
    }
}
