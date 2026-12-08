import PlacesData
import PlacesDomain
import PlacesPresentation

/// Composition Root wiring ``PlacesData`` adapters, ``PlacesDomain`` use cases, and ``PlacesPresentation`` ViewModels.
@MainActor
final class AppContainer {
    let coordinateFormatter: CoordinateFormatter
    let placesListViewModel: PlacesListViewModel
    let locationSearchViewModel: LocationSearchViewModel
    let customCoordinatesViewModel: CustomCoordinatesViewModel

    init(
        placesRepository: any PlacesRepository = RemotePlacesRepository(client: URLSessionHTTPClient()),
        locationSearchService: any LocationSearching = MapKitLocationSearchService(
            executor: MapKitLocationSearchExecutor()
        ),
        urlOpener: any URLOpening = UIApplicationURLOpener(),
        deepLinkConfiguration: WikipediaDeepLinkConfiguration = .default,
        coordinateFormatter: CoordinateFormatter = CoordinateFormatter(),
        errorMapper: ErrorMessageMapper = ErrorMessageMapper(),
        searchDebounceDuration: Duration = .milliseconds(300)
    ) {
        self.coordinateFormatter = coordinateFormatter

        let fetchPlacesUseCase = FetchPlacesUseCase(repository: placesRepository)
        let searchLocationsUseCase = SearchLocationsUseCase(searchService: locationSearchService)
        let createCustomPlaceUseCase = CreateCustomPlaceUseCase()

        let deepLinkBuilder = WikipediaDeepLinkBuilder(configuration: deepLinkConfiguration)
        let placeOpener = WikipediaPlaceOpener(urlBuilder: deepLinkBuilder, urlOpener: urlOpener)
        let openPlaceUseCase = OpenPlaceUseCase(opener: placeOpener)

        self.placesListViewModel = PlacesListViewModel(
            fetchPlacesUseCase: fetchPlacesUseCase,
            openPlaceUseCase: openPlaceUseCase,
            coordinateFormatter: coordinateFormatter,
            errorMapper: errorMapper
        )
        self.locationSearchViewModel = LocationSearchViewModel(
            searchLocationsUseCase: searchLocationsUseCase,
            openPlaceUseCase: openPlaceUseCase,
            coordinateFormatter: coordinateFormatter,
            errorMapper: errorMapper,
            searchDebounceDuration: searchDebounceDuration
        )
        self.customCoordinatesViewModel = CustomCoordinatesViewModel(
            createCustomPlaceUseCase: createCustomPlaceUseCase,
            openPlaceUseCase: openPlaceUseCase,
            errorMapper: errorMapper
        )
    }
}
