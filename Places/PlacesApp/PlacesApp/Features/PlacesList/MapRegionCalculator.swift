import CoreLocation
import MapKit
import PlacesDomain

/// Pure bounding-region calculator producing clamped, crash-safe `MKCoordinateRegion` values.
nonisolated enum MapRegionCalculator {
    static let worldCenter = CLLocationCoordinate2D(latitude: 20, longitude: 10)
    static let worldSpan = MKCoordinateSpan(latitudeDelta: 120, longitudeDelta: 140)
    static let focusSpan = MKCoordinateSpan(latitudeDelta: 0.15, longitudeDelta: 0.15)
    static let singlePlaceSpan = MKCoordinateSpan(latitudeDelta: 0.4, longitudeDelta: 0.4)

    static let minimumFitSpan: CLLocationDegrees = 0.25
    static let paddingMultiplier: Double = 1.45
    static let maximumLatitudeDelta: CLLocationDegrees = 160
    static let maximumLongitudeDelta: CLLocationDegrees = 340

    static var worldOverviewRegion: MKCoordinateRegion {
        MKCoordinateRegion(center: worldCenter, span: worldSpan)
    }

    static func focusRegion(for coordinate: Coordinate) -> MKCoordinateRegion {
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: coordinate.latitude, longitude: coordinate.longitude),
            span: focusSpan
        )
    }

    static func fittingRegion(for coordinates: [Coordinate]) -> MKCoordinateRegion {
        guard let first = coordinates.first else {
            return worldOverviewRegion
        }

        guard coordinates.count > 1 else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: first.latitude, longitude: first.longitude),
                span: singlePlaceSpan
            )
        }

        var minLat = first.latitude
        var maxLat = first.latitude
        var minLon = first.longitude
        var maxLon = first.longitude

        for coordinate in coordinates.dropFirst() {
            minLat = min(minLat, coordinate.latitude)
            maxLat = max(maxLat, coordinate.latitude)
            minLon = min(minLon, coordinate.longitude)
            maxLon = max(maxLon, coordinate.longitude)
        }

        let center = CLLocationCoordinate2D(
            latitude: (minLat + maxLat) / 2,
            longitude: (minLon + maxLon) / 2
        )
        let latitudeDelta = min(
            max((maxLat - minLat) * paddingMultiplier, minimumFitSpan),
            maximumLatitudeDelta
        )
        let longitudeDelta = min(
            max((maxLon - minLon) * paddingMultiplier, minimumFitSpan),
            maximumLongitudeDelta
        )

        return MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: latitudeDelta, longitudeDelta: longitudeDelta)
        )
    }
}
