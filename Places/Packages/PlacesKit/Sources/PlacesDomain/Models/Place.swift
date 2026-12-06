/// A geographic place that can be listed and opened in the Wikipedia app.
public struct Place: Identifiable, Hashable, Sendable {
    public let id: String
    public let name: String?
    public let subtitle: String?
    public let coordinate: Coordinate

    public init(
        id: String? = nil,
        name: String?,
        subtitle: String? = nil,
        coordinate: Coordinate
    ) {
        let normalizedName = name?.trimmedNonEmpty
        let normalizedSubtitle = subtitle?.trimmedNonEmpty

        self.name = normalizedName
        self.subtitle = normalizedSubtitle
        self.coordinate = coordinate
        self.id =
            id?.trimmedNonEmpty
            ?? "\(normalizedName ?? "")|\(normalizedSubtitle ?? "")|\(coordinate.latitude)|\(coordinate.longitude)"
    }
}
