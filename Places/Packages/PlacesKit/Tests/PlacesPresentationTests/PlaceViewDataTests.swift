import Foundation
import PlacesDomain
import PlacesPresentation
import Testing

@Suite("PlaceViewData")
struct PlaceViewDataTests {
    private let formatter = CoordinateFormatter(locale: Locale(identifier: "en_US_POSIX"))

    @Test("Maps named place without subtitle")
    func namedPlaceWithoutSubtitle() throws {
        let place = Place(
            id: "amsterdam",
            name: "Amsterdam",
            coordinate: try Coordinate(latitude: 52.3547498, longitude: 4.8339215)
        )

        let viewData = PlaceViewData(place: place, formatter: formatter)

        #expect(viewData.id == "amsterdam")
        #expect(viewData.place == place)
        #expect(viewData.title == "Amsterdam")
        #expect(viewData.isUnnamed == false)
        #expect(viewData.subtitle == nil)
        #expect(viewData.formattedCoordinates == "52.3547° N, 4.8339° E")
        #expect(
            viewData.spokenCoordinates
                == "Latitude 52.3547 degrees North, longitude 4.8339 degrees East"
        )
        #expect(
            viewData.accessibilityLabel
                == "Amsterdam. Latitude 52.3547 degrees North, longitude 4.8339 degrees East"
        )
        #expect(viewData.accessibilityHint == PlaceViewData.openInWikipediaHint)
    }

    @Test("Maps unnamed place with fallback title and VoiceOver label")
    func unnamedPlace() throws {
        let place = Place(
            name: nil,
            coordinate: try Coordinate(latitude: 40.4380638, longitude: -3.7495758)
        )

        let viewData = PlaceViewData(place: place, formatter: formatter)

        #expect(viewData.title == PlaceViewData.unnamedLocationTitle)
        #expect(viewData.isUnnamed == true)
        #expect(viewData.subtitle == nil)
        #expect(viewData.formattedCoordinates == "40.4381° N, 3.7496° W")
        #expect(
            viewData.accessibilityLabel
                == "Unnamed Location. Latitude 40.4381 degrees North, longitude 3.7496 degrees West"
        )
    }

    @Test("Maps named place with subtitle into subtitle and VoiceOver label")
    func namedPlaceWithSubtitle() throws {
        let place = Place(
            name: "Rijksmuseum",
            subtitle: "Museumstraat 1, Amsterdam",
            coordinate: try Coordinate(latitude: 52.3600, longitude: 4.8852)
        )

        let viewData = PlaceViewData(place: place, formatter: formatter)

        #expect(viewData.title == "Rijksmuseum")
        #expect(viewData.isUnnamed == false)
        #expect(viewData.subtitle == "Museumstraat 1, Amsterdam")
        #expect(
            viewData.accessibilityLabel
                == "Rijksmuseum, Museumstraat 1, Amsterdam. Latitude 52.3600 degrees North, longitude 4.8852 degrees East"
        )
    }
}
