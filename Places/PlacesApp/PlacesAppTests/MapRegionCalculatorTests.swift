import CoreLocation
import MapKit
import PlacesDomain
import Testing

@testable import PlacesApp

@Suite("MapRegionCalculator")
struct MapRegionCalculatorTests {
    @Test("Returns world overview region for empty coordinate list")
    func emptyListReturnsWorldOverview() {
        let region = MapRegionCalculator.fittingRegion(for: [])

        #expect(region.center.latitude == MapRegionCalculator.worldCenter.latitude)
        #expect(region.center.longitude == MapRegionCalculator.worldCenter.longitude)
        #expect(region.span.latitudeDelta == MapRegionCalculator.worldSpan.latitudeDelta)
        #expect(region.span.longitudeDelta == MapRegionCalculator.worldSpan.longitudeDelta)
    }

    @Test("Centers on single coordinate with single-place span")
    func singleCoordinateUsesSinglePlaceSpan() throws {
        let amsterdam = try Coordinate(latitude: 52.3547498, longitude: 4.8339215)
        let region = MapRegionCalculator.fittingRegion(for: [amsterdam])

        #expect(region.center.latitude == amsterdam.latitude)
        #expect(region.center.longitude == amsterdam.longitude)
        #expect(region.span.latitudeDelta == MapRegionCalculator.singlePlaceSpan.latitudeDelta)
        #expect(region.span.longitudeDelta == MapRegionCalculator.singlePlaceSpan.longitudeDelta)
    }

    @Test("Computes padded bounding region for multiple cities")
    func multipleCitiesComputePaddedRegion() throws {
        let coordinates = [
            try Coordinate(latitude: 52.3547498, longitude: 4.8339215),
            try Coordinate(latitude: 19.0823998, longitude: 72.8111468),
            try Coordinate(latitude: 55.6713442, longitude: 12.523785),
            try Coordinate(latitude: 40.4380638, longitude: -3.7495758),
        ]

        let region = MapRegionCalculator.fittingRegion(for: coordinates)

        let expectedCenterLat = (19.0823998 + 55.6713442) / 2
        let expectedCenterLon = (-3.7495758 + 72.8111468) / 2
        let expectedLatDelta = (55.6713442 - 19.0823998) * MapRegionCalculator.paddingMultiplier
        let expectedLonDelta = (72.8111468 - -3.7495758) * MapRegionCalculator.paddingMultiplier

        #expect(abs(region.center.latitude - expectedCenterLat) < 0.0001)
        #expect(abs(region.center.longitude - expectedCenterLon) < 0.0001)
        #expect(abs(region.span.latitudeDelta - expectedLatDelta) < 0.0001)
        #expect(abs(region.span.longitudeDelta - expectedLonDelta) < 0.0001)
    }

    @Test("Enforces minimum fit span for very close coordinates")
    func closeCoordinatesRespectMinimumSpan() throws {
        let coordinates = [
            try Coordinate(latitude: 52.3547, longitude: 4.8339),
            try Coordinate(latitude: 52.3548, longitude: 4.8340),
        ]

        let region = MapRegionCalculator.fittingRegion(for: coordinates)

        #expect(region.span.latitudeDelta == MapRegionCalculator.minimumFitSpan)
        #expect(region.span.longitudeDelta == MapRegionCalculator.minimumFitSpan)
    }

    @Test("Clamps extreme and antipodal coordinates within safe MKCoordinateRegion bounds")
    func extremeCoordinatesClampSpan() throws {
        let coordinates = [
            try Coordinate(latitude: -90, longitude: -180),
            try Coordinate(latitude: 90, longitude: 180),
        ]

        let region = MapRegionCalculator.fittingRegion(for: coordinates)

        #expect(region.center.latitude == 0)
        #expect(region.center.longitude == 0)
        #expect(region.span.latitudeDelta == MapRegionCalculator.maximumLatitudeDelta)
        #expect(region.span.longitudeDelta == MapRegionCalculator.maximumLongitudeDelta)
    }

    @Test("Focus region centers directly on coordinate with city-level span")
    func focusRegionCentersOnCoordinate() throws {
        let madrid = try Coordinate(latitude: 40.4380638, longitude: -3.7495758)
        let region = MapRegionCalculator.focusRegion(for: madrid)

        #expect(region.center.latitude == madrid.latitude)
        #expect(region.center.longitude == madrid.longitude)
        #expect(region.span.latitudeDelta == MapRegionCalculator.focusSpan.latitudeDelta)
        #expect(region.span.longitudeDelta == MapRegionCalculator.focusSpan.longitudeDelta)
    }
}
