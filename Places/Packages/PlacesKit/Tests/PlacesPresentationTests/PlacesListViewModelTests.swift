import Foundation
import PlacesDomain
import PlacesPresentation
import Testing

// MARK: - Test Doubles

private actor MockFetchPlacesUseCase: FetchPlacesUseCaseProtocol {
    private var queuedResults: [Result<[Place], PlacesLoadError>]
    private(set) var callCount = 0
    private var gateContinuation: CheckedContinuation<Void, Never>?
    private var onStartContinuation: CheckedContinuation<Void, Never>?
    private var shouldSuspend = false

    init(results: [Result<[Place], PlacesLoadError>]) {
        self.queuedResults = results
    }

    func suspendNextCall() {
        shouldSuspend = true
    }

    func waitUntilStarted() async {
        if gateContinuation != nil {
            return
        }
        await withCheckedContinuation { continuation in
            onStartContinuation = continuation
        }
    }

    func resumeSuspendedCall() {
        gateContinuation?.resume()
        gateContinuation = nil
    }

    func execute() async throws(PlacesLoadError) -> [Place] {
        callCount += 1
        if shouldSuspend {
            shouldSuspend = false
            await withCheckedContinuation { continuation in
                gateContinuation = continuation
                onStartContinuation?.resume()
                onStartContinuation = nil
            }
        }

        let next = queuedResults.isEmpty ? .success([]) : queuedResults.removeFirst()
        return try next.get()
    }
}

private actor SpyOpenPlaceUseCase: OpenPlaceUseCaseProtocol {
    private(set) var openedPlaces: [Place] = []
    private let errorToThrow: PlaceOpenError?
    private var gateContinuation: CheckedContinuation<Void, Never>?
    private var onStartContinuation: CheckedContinuation<Void, Never>?
    private var shouldSuspend = false

    init(errorToThrow: PlaceOpenError? = nil) {
        self.errorToThrow = errorToThrow
    }

    func suspendNextCall() {
        shouldSuspend = true
    }

    func waitUntilStarted() async {
        if gateContinuation != nil {
            return
        }
        await withCheckedContinuation { continuation in
            onStartContinuation = continuation
        }
    }

    func resumeSuspendedCall() {
        gateContinuation?.resume()
        gateContinuation = nil
    }

    func execute(place: Place) async throws(PlaceOpenError) {
        openedPlaces.append(place)
        if shouldSuspend {
            shouldSuspend = false
            await withCheckedContinuation { continuation in
                gateContinuation = continuation
                onStartContinuation?.resume()
                onStartContinuation = nil
            }
        }
        if let errorToThrow {
            throw errorToThrow
        }
    }
}

// MARK: - Suite

@Suite("PlacesListViewModel")
@MainActor
struct PlacesListViewModelTests {
    private let formatter = CoordinateFormatter(locale: Locale(identifier: "en_US_POSIX"))
    private let mapper = ErrorMessageMapper(locale: Locale(identifier: "en_US_POSIX"))

    private func makeSamplePlaces() throws -> [Place] {
        [
            Place(
                id: "amsterdam",
                name: "Amsterdam",
                coordinate: try Coordinate(latitude: 52.3547498, longitude: 4.8339215)
            ),
            Place(
                id: "unnamed",
                name: nil,
                coordinate: try Coordinate(latitude: 40.4380638, longitude: -3.7495758)
            ),
        ]
    }

    private func makeViewModel(
        fetchUseCase: any FetchPlacesUseCaseProtocol,
        openUseCase: any OpenPlaceUseCaseProtocol = SpyOpenPlaceUseCase()
    ) -> PlacesListViewModel {
        PlacesListViewModel(
            fetchPlacesUseCase: fetchUseCase,
            openPlaceUseCase: openUseCase,
            coordinateFormatter: formatter,
            errorMapper: mapper
        )
    }

    @Test("Starts in idle state with no active alerts or announcements")
    func initialState() {
        let viewModel = makeViewModel(fetchUseCase: MockFetchPlacesUseCase(results: []))

        #expect(viewModel.state == .idle)
        #expect(viewModel.isRefreshing == false)
        #expect(viewModel.openingPlaceID == nil)
        #expect(viewModel.alert == nil)
        #expect(viewModel.pendingAnnouncement == nil)
    }

    @Test("loadIfNeeded loads once and skips subsequent calls once loaded")
    func loadIfNeededLoadsOnce() async throws {
        let places = try makeSamplePlaces()
        let fetchUseCase = MockFetchPlacesUseCase(results: [.success(places)])
        let viewModel = makeViewModel(fetchUseCase: fetchUseCase)

        await viewModel.loadIfNeeded()
        await viewModel.loadIfNeeded()

        #expect(await fetchUseCase.callCount == 1)
        let expectedItems = places.map { PlaceViewData(place: $0, formatter: formatter) }
        #expect(viewModel.state == .loaded(expectedItems))
        #expect(viewModel.pendingAnnouncement?.message == "Loaded 2 places.")
    }

    @Test("loadPlaces announces singular count when exactly one place is returned")
    func loadPlacesSingularAnnouncement() async throws {
        let singlePlace = [
            Place(name: "Amsterdam", coordinate: try Coordinate(latitude: 52.3547, longitude: 4.8339))
        ]
        let viewModel = makeViewModel(fetchUseCase: MockFetchPlacesUseCase(results: [.success(singlePlace)]))

        await viewModel.loadPlaces()

        #expect(viewModel.pendingAnnouncement?.message == "Loaded 1 place.")
    }

    @Test("loadPlaces transitions to empty when repository returns no places")
    func loadPlacesEmpty() async {
        let viewModel = makeViewModel(fetchUseCase: MockFetchPlacesUseCase(results: [.success([])]))

        await viewModel.loadPlaces()

        #expect(viewModel.state == .empty)
        #expect(viewModel.pendingAnnouncement?.message == "No places available.")
    }

    @Test("loadPlaces transitions to failed and announces error description on failure")
    func loadPlacesFailure() async {
        let viewModel = makeViewModel(fetchUseCase: MockFetchPlacesUseCase(results: [.failure(.networkUnavailable)]))

        await viewModel.loadPlaces()

        let expectedError = mapper.errorViewData(for: PlacesLoadError.networkUnavailable)
        #expect(viewModel.state == .failed(expectedError))
        #expect(viewModel.pendingAnnouncement?.message == expectedError.accessibilityDescription)
    }

    @Test("loadPlaces ignores cancellation and restores previous state")
    func loadPlacesCancellationRestoresPreviousState() async {
        let viewModel = makeViewModel(
            fetchUseCase: MockFetchPlacesUseCase(
                results: [
                    .failure(.cancelled),
                    .failure(.serverError(statusCode: 500)),
                    .failure(.cancelled),
                ]
            )
        )

        await viewModel.loadPlaces()
        #expect(viewModel.state == .idle)

        await viewModel.loadPlaces()
        let expectedError = mapper.errorViewData(for: .serverError(statusCode: 500))
        #expect(viewModel.state == .failed(expectedError))

        await viewModel.loadPlaces()
        #expect(viewModel.state == .failed(expectedError))
    }

    @Test("loadPlaces ignores concurrent calls while already loading")
    func loadPlacesGuardsConcurrentLoads() async throws {
        let places = try makeSamplePlaces()
        let fetchUseCase = MockFetchPlacesUseCase(results: [.success(places), .success([])])
        await fetchUseCase.suspendNextCall()
        let viewModel = makeViewModel(fetchUseCase: fetchUseCase)

        let firstLoad = Task { await viewModel.loadPlaces() }
        await fetchUseCase.waitUntilStarted()

        #expect(viewModel.state == .loading)
        await viewModel.loadPlaces()
        await viewModel.refresh()

        await fetchUseCase.resumeSuspendedCall()
        await firstLoad.value

        #expect(await fetchUseCase.callCount == 1)
        #expect(viewModel.state == .loaded(places.map { PlaceViewData(place: $0, formatter: formatter) }))
    }

    @Test("refresh keeps loaded items visible during refresh and surfaces alert on failure")
    func refreshFailurePreservesLoadedItems() async throws {
        let places = try makeSamplePlaces()
        let fetchUseCase = MockFetchPlacesUseCase(results: [.success(places), .failure(.networkUnavailable)])
        let viewModel = makeViewModel(fetchUseCase: fetchUseCase)

        await viewModel.loadPlaces()
        viewModel.consumeAnnouncement()

        let result = await viewModel.refresh()

        let expectedItems = places.map { PlaceViewData(place: $0, formatter: formatter) }
        #expect(result == .failed)
        #expect(viewModel.state == .loaded(expectedItems))
        #expect(viewModel.isRefreshing == false)
        #expect(viewModel.alert == mapper.alert(for: .networkUnavailable))
        #expect(viewModel.pendingAnnouncement == nil)
    }

    @Test("refresh updates loaded items on success and ignores concurrent refresh calls")
    func refreshSuccessAndConcurrencyGuard() async throws {
        let initialPlaces = try makeSamplePlaces()
        let updatedPlaces = [
            Place(
                id: "copenhagen",
                name: "Copenhagen",
                coordinate: try Coordinate(latitude: 55.6713, longitude: 12.5238)
            )
        ]
        let fetchUseCase = MockFetchPlacesUseCase(results: [.success(initialPlaces), .success(updatedPlaces)])
        let viewModel = makeViewModel(fetchUseCase: fetchUseCase)

        await viewModel.loadPlaces()
        await fetchUseCase.suspendNextCall()

        let refreshTask = Task { await viewModel.refresh() }
        await fetchUseCase.waitUntilStarted()

        #expect(viewModel.isRefreshing == true)
        #expect(viewModel.state == .loaded(initialPlaces.map { PlaceViewData(place: $0, formatter: formatter) }))

        let duplicateRefresh = await viewModel.refresh()
        #expect(duplicateRefresh == .ignored)
        await viewModel.loadPlaces()

        await fetchUseCase.resumeSuspendedCall()
        let firstRefresh = await refreshTask.value

        #expect(firstRefresh == .succeeded)
        #expect(await fetchUseCase.callCount == 2)
        #expect(viewModel.isRefreshing == false)
        #expect(viewModel.state == .loaded(updatedPlaces.map { PlaceViewData(place: $0, formatter: formatter) }))
        #expect(viewModel.pendingAnnouncement?.message == "Loaded 1 place.")
    }

    @Test("refresh recovers from failed state and handles failure when not previously loaded")
    func refreshFromFailedState() async throws {
        let places = try makeSamplePlaces()
        let fetchUseCase = MockFetchPlacesUseCase(
            results: [.failure(.networkUnavailable), .failure(.decodingFailed), .failure(.cancelled), .success(places)]
        )
        let viewModel = makeViewModel(fetchUseCase: fetchUseCase)

        await viewModel.loadPlaces()
        #expect(viewModel.state == .failed(mapper.errorViewData(for: PlacesLoadError.networkUnavailable)))

        #expect(await viewModel.refresh() == .failed)
        #expect(viewModel.state == .failed(mapper.errorViewData(for: .decodingFailed)))
        #expect(viewModel.alert == nil)

        #expect(await viewModel.refresh() == .ignored)
        #expect(viewModel.state == .failed(mapper.errorViewData(for: .decodingFailed)))

        #expect(await viewModel.refresh() == .succeeded)
        #expect(viewModel.state == .loaded(places.map { PlaceViewData(place: $0, formatter: formatter) }))
    }

    @Test("open forwards exact place, resets openingPlaceID, and prevents concurrent double-tap")
    func openPreventsDoubleTap() async throws {
        let places = try makeSamplePlaces()
        let openSpy = SpyOpenPlaceUseCase()
        await openSpy.suspendNextCall()
        let viewModel = makeViewModel(
            fetchUseCase: MockFetchPlacesUseCase(results: [.success(places)]),
            openUseCase: openSpy
        )

        let item = PlaceViewData(place: places[0], formatter: formatter)
        let firstOpen = Task { await viewModel.open(item) }
        await openSpy.waitUntilStarted()

        #expect(viewModel.openingPlaceID == item.id)
        await viewModel.open(item)

        await openSpy.resumeSuspendedCall()
        await firstOpen.value

        #expect(viewModel.openingPlaceID == nil)
        #expect(await openSpy.openedPlaces == [places[0]])
        #expect(viewModel.alert == nil)
    }

    @Test("open failure surfaces alert and dismissAlert/consumeAnnouncement clear state")
    func openFailureAndCleanup() async throws {
        let places = try makeSamplePlaces()
        let openSpy = SpyOpenPlaceUseCase(errorToThrow: .cannotOpenApplication)
        let viewModel = makeViewModel(
            fetchUseCase: MockFetchPlacesUseCase(results: [.success(places)]),
            openUseCase: openSpy
        )

        await viewModel.loadPlaces()
        #expect(viewModel.pendingAnnouncement != nil)
        viewModel.consumeAnnouncement()
        #expect(viewModel.pendingAnnouncement == nil)

        let item = PlaceViewData(place: places[0], formatter: formatter)
        await viewModel.open(item)

        #expect(viewModel.openingPlaceID == nil)
        #expect(viewModel.alert == mapper.alert(for: .cannotOpenApplication, placeName: "Amsterdam"))
        #expect(viewModel.pendingAnnouncement == nil)

        viewModel.dismissAlert()
        #expect(viewModel.alert == nil)
    }

    @Test("Cancelling calling Task mid-flight restores previous state on loadPlaces and preserves state on refresh")
    func taskCancellationMidFlight() async throws {
        let places = try makeSamplePlaces()

        // 1. loadPlaces Task cancelled while returning success -> restores .idle.
        let loadSuccessMock = MockFetchPlacesUseCase(results: [.success(places)])
        await loadSuccessMock.suspendNextCall()
        let loadSuccessVM = makeViewModel(fetchUseCase: loadSuccessMock)
        let loadSuccessTask = Task { await loadSuccessVM.loadPlaces() }
        await loadSuccessMock.waitUntilStarted()
        loadSuccessTask.cancel()
        await loadSuccessMock.resumeSuspendedCall()
        await loadSuccessTask.value
        #expect(loadSuccessVM.state == .idle)

        // 2. loadPlaces Task cancelled while throwing error -> restores .idle instead of sticking on .loading.
        let loadErrorMock = MockFetchPlacesUseCase(results: [.failure(.networkUnavailable)])
        await loadErrorMock.suspendNextCall()
        let loadErrorVM = makeViewModel(fetchUseCase: loadErrorMock)
        let loadErrorTask = Task { await loadErrorVM.loadPlaces() }
        await loadErrorMock.waitUntilStarted()
        loadErrorTask.cancel()
        await loadErrorMock.resumeSuspendedCall()
        await loadErrorTask.value
        #expect(loadErrorVM.state == .idle)

        // 3. refresh Task cancelled while returning success or error -> preserves existing loaded items and resets flag.
        let refreshMock = MockFetchPlacesUseCase(
            results: [.success(places), .success([]), .failure(.networkUnavailable)]
        )
        let refreshVM = makeViewModel(fetchUseCase: refreshMock)
        await refreshVM.loadPlaces()
        let expectedItems = places.map { PlaceViewData(place: $0, formatter: formatter) }

        await refreshMock.suspendNextCall()
        let refreshSuccessTask = Task { await refreshVM.refresh() }
        await refreshMock.waitUntilStarted()
        refreshSuccessTask.cancel()
        await refreshMock.resumeSuspendedCall()
        #expect(await refreshSuccessTask.value == .ignored)
        #expect(refreshVM.isRefreshing == false)
        #expect(refreshVM.state == .loaded(expectedItems))

        await refreshMock.suspendNextCall()
        let refreshErrorTask = Task { await refreshVM.refresh() }
        await refreshMock.waitUntilStarted()
        refreshErrorTask.cancel()
        await refreshMock.resumeSuspendedCall()
        #expect(await refreshErrorTask.value == .ignored)
        #expect(refreshVM.isRefreshing == false)
        #expect(refreshVM.state == .loaded(expectedItems))
        #expect(refreshVM.alert == nil)
    }
}
