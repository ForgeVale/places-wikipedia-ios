import PlacesDomain
import Testing

// MARK: - Test Doubles

private struct StubPlacesRepository: PlacesRepository {
    let result: Result<[Place], PlacesLoadError>

    func fetchPlaces() async throws(PlacesLoadError) -> [Place] {
        try result.get()
    }
}

private actor SpyPlaceOpener: PlaceOpening {
    private(set) var openedPlaces: [Place] = []
    private let errorToThrow: PlaceOpenError?

    init(errorToThrow: PlaceOpenError? = nil) {
        self.errorToThrow = errorToThrow
    }

    func open(_ place: Place) async throws(PlaceOpenError) {
        openedPlaces.append(place)
        if let errorToThrow {
            throw errorToThrow
        }
    }
}

private actor SpyLocationSearchService: LocationSearching {
    private(set) var receivedQueries: [String] = []
    private let result: Result<[Place], LocationSearchError>

    init(result: Result<[Place], LocationSearchError>) {
        self.result = result
    }

    func search(query: String) async throws(LocationSearchError) -> [Place] {
        receivedQueries.append(query)
        return try result.get()
    }
}

// MARK: - Use Case Tests

@Suite("Domain Use Cases")
struct UseCasesTests {
    @Test("FetchPlacesUseCase returns places from repository")
    func fetchPlacesSuccess() async throws {
        let expected = [
            Place(
                name: "Amsterdam",
                coordinate: try Coordinate(latitude: 52.3547498, longitude: 4.8339215)
            )
        ]
        let useCase = FetchPlacesUseCase(repository: StubPlacesRepository(result: .success(expected)))

        let places = try await useCase.execute()
        #expect(places == expected)
    }

    @Test("FetchPlacesUseCase propagates typed repository error")
    func fetchPlacesFailure() async {
        let useCase = FetchPlacesUseCase(
            repository: StubPlacesRepository(result: .failure(.networkUnavailable))
        )

        await #expect(throws: PlacesLoadError.networkUnavailable) {
            _ = try await useCase.execute()
        }
    }

    @Test("OpenPlaceUseCase forwards exact place to opener")
    func openPlaceSuccess() async throws {
        let place = Place(
            name: "Copenhagen",
            coordinate: try Coordinate(latitude: 55.6713442, longitude: 12.523785)
        )
        let spy = SpyPlaceOpener()
        let useCase = OpenPlaceUseCase(opener: spy)

        try await useCase.execute(place: place)

        let opened = await spy.openedPlaces
        #expect(opened == [place])
    }

    @Test("OpenPlaceUseCase propagates typed launch error")
    func openPlaceFailure() async throws {
        let place = Place(
            name: "Mumbai",
            coordinate: try Coordinate(latitude: 19.0823998, longitude: 72.8111468)
        )
        let spy = SpyPlaceOpener(errorToThrow: .cannotOpenApplication)
        let useCase = OpenPlaceUseCase(opener: spy)

        await #expect(throws: PlaceOpenError.cannotOpenApplication) {
            try await useCase.execute(place: place)
        }
    }

    @Test("CreateCustomPlaceUseCase creates Place with trimmed optional name")
    func createCustomPlaceSuccess() throws {
        let useCase = CreateCustomPlaceUseCase()

        let result = useCase.execute(
            name: "  Dam Square  ",
            latitude: "52,3731",
            longitude: "4,8926"
        )

        let expected = Place(
            name: "Dam Square",
            coordinate: try Coordinate(latitude: 52.3731, longitude: 4.8926)
        )
        #expect(result == .success(expected))
    }

    @Test("CreateCustomPlaceUseCase allows unnamed custom place")
    func createUnnamedCustomPlace() throws {
        let useCase = CreateCustomPlaceUseCase()

        let result = useCase.execute(name: "   ", latitude: "40.4380638", longitude: "-3.7495758")

        let place = try result.get()
        #expect(place.name == nil)
        #expect(place.coordinate == (try Coordinate(latitude: 40.4380638, longitude: -3.7495758)))
    }

    @Test("CreateCustomPlaceUseCase returns field validation errors")
    func createCustomPlaceValidationFailure() {
        let useCase = CreateCustomPlaceUseCase()

        let result = useCase.execute(name: "Nowhere", latitude: "invalid", longitude: "200")

        #expect(
            result
                == .failure(
                    CustomCoordinateValidationError(
                        latitudeError: .invalidNumber,
                        longitudeError: .outOfRange(min: -180, max: 180)
                    )
                )
        )
    }

    @Test("SearchLocationsUseCase trims query before calling service")
    func searchLocationsTrimsQuery() async throws {
        let expected = [
            Place(
                name: "Rijksmuseum",
                subtitle: "Amsterdam, Netherlands",
                coordinate: try Coordinate(latitude: 52.3600, longitude: 4.8852)
            )
        ]
        let spy = SpyLocationSearchService(result: .success(expected))
        let useCase = SearchLocationsUseCase(searchService: spy)

        let results = try await useCase.execute(query: "  Rijksmuseum \n")

        #expect(results == expected)
        #expect(await spy.receivedQueries == ["Rijksmuseum"])
    }

    @Test(
        "SearchLocationsUseCase rejects blank queries without invoking search service",
        arguments: ["", "   ", "\n\t"]
    )
    func searchLocationsRejectsBlankQuery(query: String) async {
        let spy = SpyLocationSearchService(result: .success([]))
        let useCase = SearchLocationsUseCase(searchService: spy)

        await #expect(throws: LocationSearchError.emptyQuery) {
            _ = try await useCase.execute(query: query)
        }
        #expect(await spy.receivedQueries.isEmpty)
    }

    @Test("SearchLocationsUseCase propagates service errors")
    func searchLocationsPropagatesError() async {
        let spy = SpyLocationSearchService(result: .failure(.networkUnavailable))
        let useCase = SearchLocationsUseCase(searchService: spy)

        await #expect(throws: LocationSearchError.networkUnavailable) {
            _ = try await useCase.execute(query: "Amsterdam")
        }
    }
}
