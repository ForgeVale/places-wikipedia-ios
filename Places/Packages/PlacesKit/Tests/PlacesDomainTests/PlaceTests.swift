import PlacesDomain
import Testing

@Suite("Place")
struct PlaceTests {
    @Test("Trims whitespace from name and subtitle")
    func trimsNameAndSubtitle() throws {
        let coordinate = try Coordinate(latitude: 52.3547498, longitude: 4.8339215)
        let place = Place(
            name: "  Amsterdam \n",
            subtitle: "  Netherlands  ",
            coordinate: coordinate
        )

        #expect(place.name == "Amsterdam")
        #expect(place.subtitle == "Netherlands")
    }

    @Test(
        "Normalizes nil and blank names to nil",
        arguments: [nil, "", "   ", "\t\n"]
    )
    func normalizesBlankNames(rawName: String?) throws {
        let coordinate = try Coordinate(latitude: 40.4380638, longitude: -3.7495758)
        let place = Place(name: rawName, subtitle: "   ", coordinate: coordinate)

        #expect(place.name == nil)
        #expect(place.subtitle == nil)
    }

    @Test("Generates deterministic identity for equal values")
    func deterministicIdentity() throws {
        let coordinate = try Coordinate(latitude: 55.6713442, longitude: 12.523785)
        let first = Place(name: "Copenhagen", coordinate: coordinate)
        let second = Place(name: " Copenhagen ", coordinate: coordinate)

        #expect(first.id == second.id)
        #expect(first == second)
    }

    @Test("Respects explicit custom id when provided")
    func respectsExplicitID() throws {
        let coordinate = try Coordinate(latitude: 19.0823998, longitude: 72.8111468)
        let place = Place(id: "custom-mumbai", name: "Mumbai", coordinate: coordinate)

        #expect(place.id == "custom-mumbai")
    }
}
