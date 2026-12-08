import PlacesDomain

/// Layout-agnostic presentation and accessibility model for a ``Place``.
public struct PlaceViewData: Identifiable, Equatable, Sendable {
    public static let unnamedLocationTitle = "Unnamed Location"
    public static let openInWikipediaHint = "Opens this location in Wikipedia"

    public let id: String
    public let place: Place
    public let title: String
    public let isUnnamed: Bool
    public let subtitle: String?
    public let formattedCoordinates: String
    public let spokenCoordinates: String
    public let accessibilityLabel: String
    public let accessibilityHint: String

    public init(
        place: Place,
        formatter: CoordinateFormatter = CoordinateFormatter()
    ) {
        let resolvedTitle = place.name ?? Self.unnamedLocationTitle
        let spokenCoordinates = formatter.accessibilityString(for: place.coordinate)

        self.id = place.id
        self.place = place
        self.title = resolvedTitle
        self.isUnnamed = place.name == nil
        self.subtitle = place.subtitle
        self.formattedCoordinates = formatter.displayString(for: place.coordinate)
        self.spokenCoordinates = spokenCoordinates
        self.accessibilityLabel =
            if let subtitle = place.subtitle {
                "\(resolvedTitle), \(subtitle). \(spokenCoordinates)"
            } else {
                "\(resolvedTitle). \(spokenCoordinates)"
            }
        self.accessibilityHint = Self.openInWikipediaHint
    }
}
