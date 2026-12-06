import Foundation
import PlacesDomain

/// Maps typed ``PlacesDomain`` errors into user-facing presentation models and field validation messages.
public struct ErrorMessageMapper: Sendable {
    private let locale: Locale

    public init(locale: Locale = .current) {
        self.locale = locale
    }

    public func errorViewData(for error: PlacesLoadError) -> PlacesErrorViewData {
        switch error {
        case .networkUnavailable:
            return PlacesErrorViewData(
                title: "No Connection",
                message: "Unable to reach the server. Check your internet connection and try again."
            )
        case .serverError(let statusCode):
            return PlacesErrorViewData(
                title: "Server Error",
                message: "The server returned an unexpected error (HTTP \(statusCode)). Please try again later."
            )
        case .invalidResponse, .decodingFailed:
            return PlacesErrorViewData(
                title: "Unable to Load Places",
                message: "The places data could not be read. Please try again later."
            )
        case .cancelled, .unknown:
            return PlacesErrorViewData(
                title: "Something Went Wrong",
                message: "An unexpected error occurred while loading places. Please try again."
            )
        }
    }

    public func alert(for error: PlacesLoadError) -> PresentationAlert {
        let viewData = errorViewData(for: error)
        return PresentationAlert(title: viewData.title, message: viewData.message)
    }

    public func alert(for error: PlaceOpenError, placeName: String? = nil) -> PresentationAlert {
        switch error {
        case .cannotOpenApplication:
            let trimmedName = placeName?.trimmingCharacters(in: .whitespacesAndNewlines)
            let locationReference =
                if let trimmedName, !trimmedName.isEmpty {
                    trimmedName
                } else {
                    "this location"
                }

            return PresentationAlert(
                title: "Wikipedia Not Available",
                message:
                    "Wikipedia could not be opened for \(locationReference). Make sure the modified Wikipedia app is installed."
            )
        case .invalidURL:
            return PresentationAlert(
                title: "Invalid Location",
                message: "A valid Wikipedia link could not be created for this location."
            )
        }
    }

    public func errorViewData(for error: LocationSearchError) -> PlacesErrorViewData {
        switch error {
        case .networkUnavailable:
            return PlacesErrorViewData(
                title: "No Connection",
                message: "Unable to search right now. Check your internet connection and try again."
            )
        case .emptyQuery:
            return PlacesErrorViewData(
                title: "Enter a Location",
                message: "Enter a place name or street address to search."
            )
        case .searchFailed, .cancelled:
            return PlacesErrorViewData(
                title: "Search Unavailable",
                message: "Unable to complete your location search right now. Please try again."
            )
        }
    }

    public func latitudeErrorMessage(for error: CoordinateFieldError) -> String {
        switch error {
        case .empty:
            return "Enter a latitude."
        case .invalidNumber:
            return "Enter a valid number for latitude."
        case .outOfRange(let min, let max):
            return "Latitude must be between \(formatBound(min)) and \(formatBound(max))."
        }
    }

    public func longitudeErrorMessage(for error: CoordinateFieldError) -> String {
        switch error {
        case .empty:
            return "Enter a longitude."
        case .invalidNumber:
            return "Enter a valid number for longitude."
        case .outOfRange(let min, let max):
            return "Longitude must be between \(formatBound(min)) and \(formatBound(max))."
        }
    }

    private func formatBound(_ value: Double) -> String {
        value.formatted(
            .number
                .locale(locale)
                .grouping(.never)
                .precision(.fractionLength(0...4))
        )
    }
}
