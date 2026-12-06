import Foundation
import PlacesData
import PlacesDomain
import Testing

@Suite("WikipediaDeepLinkBuilder")
struct WikipediaDeepLinkBuilderTests {
    @Test("Builds Wikipedia Places deep link for a named place")
    func buildsURLForNamedPlace() throws {
        let builder = WikipediaDeepLinkBuilder()
        let place = Place(
            name: "Amsterdam",
            coordinate: try Coordinate(latitude: 52.3547498, longitude: 4.8339215)
        )

        let url = try #require(builder.makeURL(for: place))

        #expect(url.absoluteString == "wikipedia://places?lat=52.3547498&lon=4.8339215&name=Amsterdam")
    }

    @Test("Omits name query item completely when place has no name")
    func omitsNameWhenNil() throws {
        let builder = WikipediaDeepLinkBuilder()
        let place = Place(
            name: nil,
            coordinate: try Coordinate(latitude: 40.4380638, longitude: -3.7495758)
        )

        let url = try #require(builder.makeURL(for: place))

        #expect(url.absoluteString == "wikipedia://places?lat=40.4380638&lon=-3.7495758")
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))
        #expect(components.queryItems?.contains(where: { $0.name == "name" }) == false)
    }

    @Test(
        "Percent-encodes spaces, ampersands, and diacritics in place names",
        arguments: [
            "São Paulo",
            "Zürich Hauptbahnhof",
            "A & B",
            "New York & Co.",
        ]
    )
    func percentEncodesSpecialCharactersInName(name: String) throws {
        let builder = WikipediaDeepLinkBuilder()
        let place = Place(
            name: name,
            coordinate: try Coordinate(latitude: 47.3779, longitude: 8.5402)
        )

        let url = try #require(builder.makeURL(for: place))
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: false))

        #expect(components.scheme == "wikipedia")
        #expect(components.host == "places")
        #expect(components.queryItems?.count == 3)
        #expect(components.queryItems?.first(where: { $0.name == "name" })?.value == name)

        if name.contains("&") {
            let query = try #require(url.query)
            #expect(query.contains("%26"))
        }
    }

    @Test("Formats small decimals, negative coordinates, and zero without scientific notation")
    func formatsCoordinatesWithoutScientificNotation() throws {
        let builder = WikipediaDeepLinkBuilder()

        let tinyPlace = Place(
            name: nil,
            coordinate: try Coordinate(latitude: 0.00001, longitude: -0.00001)
        )
        let tinyURL = try #require(builder.makeURL(for: tinyPlace))
        #expect(tinyURL.absoluteString == "wikipedia://places?lat=0.00001&lon=-0.00001")

        let zeroPlace = Place(
            name: nil,
            coordinate: try Coordinate(latitude: 0.0, longitude: -0.0)
        )
        let zeroURL = try #require(builder.makeURL(for: zeroPlace))
        #expect(zeroURL.absoluteString == "wikipedia://places?lat=0&lon=0")

        let negativeRoundingZeroPlace = Place(
            name: nil,
            coordinate: try Coordinate(latitude: -0.00000001, longitude: 180.0)
        )
        let roundedURL = try #require(builder.makeURL(for: negativeRoundingZeroPlace))
        #expect(roundedURL.absoluteString == "wikipedia://places?lat=0&lon=180")
    }

    @Test("Supports custom WikipediaDeepLinkConfiguration with RFC 3986 scheme characters")
    func supportsCustomConfiguration() throws {
        let configuration = WikipediaDeepLinkConfiguration(scheme: "Wiki-App+2.0", host: "map-places")
        let builder = WikipediaDeepLinkBuilder(configuration: configuration)
        let place = Place(
            name: "Copenhagen",
            coordinate: try Coordinate(latitude: 55.6713442, longitude: 12.523785)
        )

        let url = try #require(builder.makeURL(for: place))

        #expect(url.absoluteString == "Wiki-App+2.0://map-places?lat=55.6713442&lon=12.523785&name=Copenhagen")
    }

    @Test(
        "Rejects invalid scheme or host configurations by returning nil",
        arguments: [
            WikipediaDeepLinkConfiguration(scheme: "", host: "places"),
            WikipediaDeepLinkConfiguration(scheme: "wikipedia", host: ""),
            WikipediaDeepLinkConfiguration(scheme: "123bad", host: "places"),
            WikipediaDeepLinkConfiguration(scheme: "wiki scheme", host: "places"),
            WikipediaDeepLinkConfiguration(scheme: "wiki_bad", host: "places"),
            WikipediaDeepLinkConfiguration(scheme: "wikipedia", host: "places/extra"),
            WikipediaDeepLinkConfiguration(scheme: "wikipedia", host: "places?bad"),
            WikipediaDeepLinkConfiguration(scheme: "wikipedia", host: "places#frag"),
            WikipediaDeepLinkConfiguration(scheme: "wikipedia", host: "bad host"),
            WikipediaDeepLinkConfiguration(scheme: "wikipedia", host: "user@places"),
            WikipediaDeepLinkConfiguration(scheme: "wikipedia", host: "places:8080"),
        ]
    )
    func rejectsInvalidConfigurations(configuration: WikipediaDeepLinkConfiguration) throws {
        let builder = WikipediaDeepLinkBuilder(configuration: configuration)
        let place = Place(
            name: "Amsterdam",
            coordinate: try Coordinate(latitude: 52.3547498, longitude: 4.8339215)
        )

        #expect(builder.makeURL(for: place) == nil)
    }
}
