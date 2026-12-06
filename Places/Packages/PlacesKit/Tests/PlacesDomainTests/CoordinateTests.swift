import PlacesDomain
import Testing

@Suite("Coordinate")
struct CoordinateTests {
    @Test(
        "Accepts valid boundary and typical coordinates",
        arguments: [
            (0.0, 0.0),
            (-90.0, -180.0),
            (90.0, 180.0),
            (52.3547498, 4.8339215),
            (-33.8688, 151.2093),
        ]
    )
    func validCoordinates(latitude: Double, longitude: Double) throws {
        let coordinate = try Coordinate(latitude: latitude, longitude: longitude)
        #expect(coordinate.latitude == latitude)
        #expect(coordinate.longitude == longitude)
    }

    @Test("Normalizes negative zero to positive zero")
    func normalizesNegativeZero() throws {
        let coordinate = try Coordinate(latitude: -0.0, longitude: -0.0)
        #expect(coordinate.latitude.sign == .plus)
        #expect(coordinate.longitude.sign == .plus)
        #expect(coordinate == (try Coordinate(latitude: 0.0, longitude: 0.0)))
    }

    @Test(
        "Rejects out-of-range latitudes",
        arguments: [-90.0001, 90.0001, -180.0, 180.0]
    )
    func outOfRangeLatitude(latitude: Double) {
        #expect(throws: CoordinateError.latitudeOutOfRange(latitude)) {
            _ = try Coordinate(latitude: latitude, longitude: 0.0)
        }
    }

    @Test(
        "Rejects out-of-range longitudes",
        arguments: [-180.0001, 180.0001, -360.0, 360.0]
    )
    func outOfRangeLongitude(longitude: Double) {
        #expect(throws: CoordinateError.longitudeOutOfRange(longitude)) {
            _ = try Coordinate(latitude: 0.0, longitude: longitude)
        }
    }

    @Test(
        "Rejects non-finite latitudes",
        arguments: [Double.nan, Double.infinity, -Double.infinity]
    )
    func nonFiniteLatitude(latitude: Double) {
        #expect(throws: CoordinateError.nonFiniteLatitude) {
            _ = try Coordinate(latitude: latitude, longitude: 0.0)
        }
    }

    @Test(
        "Rejects non-finite longitudes",
        arguments: [Double.nan, Double.infinity, -Double.infinity]
    )
    func nonFiniteLongitude(longitude: Double) {
        #expect(throws: CoordinateError.nonFiniteLongitude) {
            _ = try Coordinate(latitude: 0.0, longitude: longitude)
        }
    }
}
