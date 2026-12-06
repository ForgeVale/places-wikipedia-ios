import Foundation
import PlacesDomain
import PlacesPresentation
import Testing

// MARK: - Test Doubles

private actor CoordinatesSpyOpenPlaceUseCase: OpenPlaceUseCaseProtocol {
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

@Suite("CustomCoordinatesViewModel")
@MainActor
struct CustomCoordinatesViewModelTests {
    private let mapper = ErrorMessageMapper(locale: Locale(identifier: "en_US_POSIX"))

    private func makeViewModel(
        openUseCase: any OpenPlaceUseCaseProtocol = CoordinatesSpyOpenPlaceUseCase()
    ) -> CustomCoordinatesViewModel {
        CustomCoordinatesViewModel(
            createCustomPlaceUseCase: CreateCustomPlaceUseCase(),
            openPlaceUseCase: openUseCase,
            errorMapper: mapper
        )
    }

    @Test("validate returns validated Place and clears prior errors")
    func validateSuccess() throws {
        let viewModel = makeViewModel()
        viewModel.latitudeInput = "invalid"
        viewModel.longitudeInput = "invalid"
        #expect(viewModel.validate() == nil)
        #expect(viewModel.latitudeError != nil)
        #expect(viewModel.longitudeError != nil)

        viewModel.customName = "  Dam Square  "
        viewModel.latitudeInput = "52,3731"
        viewModel.longitudeInput = "4,8926"

        let place = try #require(viewModel.validate())
        #expect(place.name == "Dam Square")
        #expect(place.coordinate == (try Coordinate(latitude: 52.3731, longitude: 4.8926)))
        #expect(viewModel.latitudeError == nil)
        #expect(viewModel.longitudeError == nil)
    }

    @Test("submit opens valid custom place and returns true")
    func submitValidPlace() async throws {
        let openSpy = CoordinatesSpyOpenPlaceUseCase()
        let viewModel = makeViewModel(openUseCase: openSpy)
        viewModel.customName = "Amsterdam"
        viewModel.latitudeInput = "52.3547"
        viewModel.longitudeInput = "4.8339"

        let didOpen = await viewModel.submit()

        #expect(didOpen == true)
        #expect(viewModel.isOpening == false)
        #expect(viewModel.alert == nil)

        let opened = await openSpy.openedPlaces
        #expect(opened.count == 1)
        #expect(opened.first?.name == "Amsterdam")
        #expect(opened.first?.coordinate == (try Coordinate(latitude: 52.3547, longitude: 4.8339)))
    }

    @Test("Invalid latitude only sets latitudeError, leaves longitudeError nil, and announces")
    func invalidLatitudeOnly() async {
        let openSpy = CoordinatesSpyOpenPlaceUseCase()
        let viewModel = makeViewModel(openUseCase: openSpy)
        viewModel.latitudeInput = "95"
        viewModel.longitudeInput = "4.8339"

        let didOpen = await viewModel.submit()

        #expect(didOpen == false)
        #expect(viewModel.latitudeError == "Latitude must be between -90 and 90.")
        #expect(viewModel.longitudeError == nil)
        #expect(viewModel.pendingAnnouncement?.message == "Latitude must be between -90 and 90.")
        #expect(await openSpy.openedPlaces.isEmpty)
    }

    @Test("Invalid longitude only sets longitudeError and leaves latitudeError nil")
    func invalidLongitudeOnly() async {
        let viewModel = makeViewModel()
        viewModel.latitudeInput = "52.3547"
        viewModel.longitudeInput = "abc"

        let didOpen = await viewModel.submit()

        #expect(didOpen == false)
        #expect(viewModel.latitudeError == nil)
        #expect(viewModel.longitudeError == "Enter a valid number for longitude.")
        #expect(viewModel.pendingAnnouncement?.message == "Enter a valid number for longitude.")
    }

    @Test("Both invalid fields report both errors and combine them in VoiceOver announcement")
    func bothFieldsInvalid() async {
        let viewModel = makeViewModel()
        viewModel.latitudeInput = ""
        viewModel.longitudeInput = "200"

        let didOpen = await viewModel.submit()

        #expect(didOpen == false)
        #expect(viewModel.latitudeError == "Enter a latitude.")
        #expect(viewModel.longitudeError == "Longitude must be between -180 and 180.")
        #expect(
            viewModel.pendingAnnouncement?.message
                == "Enter a latitude. Longitude must be between -180 and 180."
        )
    }

    @Test("Editing latitude or longitude clears its field error, while identical writes preserve it")
    func editingClearsFieldError() async {
        let viewModel = makeViewModel()
        viewModel.latitudeInput = "invalid"
        viewModel.longitudeInput = "invalid"
        _ = await viewModel.submit()

        #expect(viewModel.latitudeError != nil)
        #expect(viewModel.longitudeError != nil)

        // Assigning identical string should not clear active errors.
        viewModel.latitudeInput = "invalid"
        viewModel.longitudeInput = "invalid"
        #expect(viewModel.latitudeError != nil)
        #expect(viewModel.longitudeError != nil)

        // Changing each input clears only its respective error.
        viewModel.latitudeInput = "52"
        #expect(viewModel.latitudeError == nil)
        #expect(viewModel.longitudeError != nil)

        viewModel.longitudeInput = "4"
        #expect(viewModel.longitudeError == nil)
    }

    @Test("Open failure presents alert for unnamed custom coordinates and prevents concurrent double-tap")
    func openFailureAndDoubleTapGuard() async {
        let openSpy = CoordinatesSpyOpenPlaceUseCase(errorToThrow: .cannotOpenApplication)
        await openSpy.suspendNextCall()
        let viewModel = makeViewModel(openUseCase: openSpy)
        viewModel.customName = "   "
        viewModel.latitudeInput = "52.3547"
        viewModel.longitudeInput = "4.8339"

        let firstSubmit = Task { await viewModel.submit() }
        await openSpy.waitUntilStarted()
        #expect(viewModel.isOpening == true)

        let duplicateSubmit = await viewModel.submit()
        #expect(duplicateSubmit == false)

        await openSpy.resumeSuspendedCall()
        let firstResult = await firstSubmit.value

        #expect(firstResult == false)
        #expect(viewModel.isOpening == false)
        #expect(await openSpy.openedPlaces.count == 1)
        #expect(viewModel.alert == mapper.alert(for: .cannotOpenApplication, placeName: nil))

        viewModel.dismissAlert()
        #expect(viewModel.alert == nil)
    }

    @Test("clear and consumeAnnouncement reset form fields, errors, and announcements")
    func clearAndConsumeAnnouncement() async {
        let viewModel = makeViewModel()
        viewModel.customName = "Test"
        viewModel.latitudeInput = "bad"
        viewModel.longitudeInput = "bad"
        _ = await viewModel.submit()

        #expect(viewModel.latitudeError != nil)
        #expect(viewModel.longitudeError != nil)
        #expect(viewModel.pendingAnnouncement != nil)

        viewModel.clear()
        viewModel.consumeAnnouncement()

        #expect(viewModel.customName == "")
        #expect(viewModel.latitudeInput == "")
        #expect(viewModel.longitudeInput == "")
        #expect(viewModel.latitudeError == nil)
        #expect(viewModel.longitudeError == nil)
        #expect(viewModel.pendingAnnouncement == nil)
    }
}
