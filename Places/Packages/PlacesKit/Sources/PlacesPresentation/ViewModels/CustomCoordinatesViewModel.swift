import Observation
import PlacesDomain

/// Presentation state and validation actions for entering custom coordinates with an optional place name.
@MainActor
@Observable
public final class CustomCoordinatesViewModel {
    public var customName: String = ""

    public var latitudeInput: String = "" {
        didSet {
            if oldValue != latitudeInput {
                latitudeError = nil
            }
        }
    }

    public var longitudeInput: String = "" {
        didSet {
            if oldValue != longitudeInput {
                longitudeError = nil
            }
        }
    }

    public private(set) var latitudeError: String?
    public private(set) var longitudeError: String?
    public private(set) var isOpening: Bool = false
    public private(set) var alert: PresentationAlert?
    public private(set) var pendingAnnouncement: AccessibilityAnnouncement?

    private let createCustomPlaceUseCase: any CreateCustomPlaceUseCaseProtocol
    private let openPlaceUseCase: any OpenPlaceUseCaseProtocol
    private let errorMapper: ErrorMessageMapper

    public init(
        createCustomPlaceUseCase: any CreateCustomPlaceUseCaseProtocol,
        openPlaceUseCase: any OpenPlaceUseCaseProtocol,
        errorMapper: ErrorMessageMapper = ErrorMessageMapper()
    ) {
        self.createCustomPlaceUseCase = createCustomPlaceUseCase
        self.openPlaceUseCase = openPlaceUseCase
        self.errorMapper = errorMapper
    }

    /// Validates the current form inputs, updating field errors and announcements on failure.
    public func validate() -> Place? {
        let result = createCustomPlaceUseCase.execute(
            name: customName,
            latitude: latitudeInput,
            longitude: longitudeInput
        )

        switch result {
        case .success(let place):
            latitudeError = nil
            longitudeError = nil
            return place
        case .failure(let validationError):
            latitudeError = validationError.latitudeError.map(errorMapper.latitudeErrorMessage(for:))
            longitudeError = validationError.longitudeError.map(errorMapper.longitudeErrorMessage(for:))

            let errorMessages = [latitudeError, longitudeError].compactMap { $0 }
            if !errorMessages.isEmpty {
                pendingAnnouncement = AccessibilityAnnouncement(message: errorMessages.joined(separator: " "))
            }
            return nil
        }
    }

    /// Validates the current inputs and opens the resulting place in Wikipedia.
    @discardableResult
    public func submit() async -> Bool {
        guard !isOpening else {
            return false
        }

        guard let place = validate() else {
            return false
        }

        isOpening = true
        defer { isOpening = false }

        do {
            try await openPlaceUseCase.execute(place: place)
            return true
        } catch {
            alert = errorMapper.alert(for: error, placeName: place.name)
            return false
        }
    }

    /// Resets all text fields and validation errors.
    public func clear() {
        customName = ""
        latitudeInput = ""
        longitudeInput = ""
        latitudeError = nil
        longitudeError = nil
    }

    public func dismissAlert() {
        alert = nil
    }

    public func consumeAnnouncement() {
        pendingAnnouncement = nil
    }
}
