import Foundation
import PlacesDomain

/// Formats validated ``Coordinate`` values into scannable visual strings and natural VoiceOver descriptions.
public struct CoordinateFormatter: Sendable {
    private let locale: Locale
    private let fractionDigits: Int

    public init(locale: Locale = .current, fractionDigits: Int = 4) {
        self.locale = locale
        self.fractionDigits = max(0, fractionDigits)
    }

    /// Formats a coordinate into a compact visual representation (for example, `"52.3547° N, 4.8339° E"`).
    public func displayString(for coordinate: Coordinate) -> String {
        let latitude = formatMagnitude(coordinate.latitude)
        let longitude = formatMagnitude(coordinate.longitude)
        let latitudeHemisphere = coordinate.latitude >= 0 ? "N" : "S"
        let longitudeHemisphere = coordinate.longitude >= 0 ? "E" : "W"

        return "\(latitude)° \(latitudeHemisphere), \(longitude)° \(longitudeHemisphere)"
    }

    /// Formats a coordinate into a natural spoken description for assistive technologies such as VoiceOver.
    public func accessibilityString(for coordinate: Coordinate) -> String {
        let latitude = formatMagnitude(coordinate.latitude)
        let longitude = formatMagnitude(coordinate.longitude)
        let latitudeDirection = coordinate.latitude >= 0 ? "North" : "South"
        let longitudeDirection = coordinate.longitude >= 0 ? "East" : "West"

        return "Latitude \(latitude) degrees \(latitudeDirection), longitude \(longitude) degrees \(longitudeDirection)"
    }

    private func formatMagnitude(_ value: Double) -> String {
        abs(value).formatted(
            .number
                .locale(locale)
                .grouping(.never)
                .precision(.fractionLength(fractionDigits))
        )
    }
}
