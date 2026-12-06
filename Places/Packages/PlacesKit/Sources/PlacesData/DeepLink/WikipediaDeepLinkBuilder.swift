import Foundation
import PlacesDomain

/// Configuration for building Wikipedia Places deep-link URLs.
public struct WikipediaDeepLinkConfiguration: Equatable, Sendable {
    public let scheme: String
    public let host: String

    public static let `default` = WikipediaDeepLinkConfiguration(scheme: "wikipedia", host: "places")

    public init(scheme: String, host: String) {
        self.scheme = scheme
        self.host = host
    }
}

/// Builds a deep-link URL targeting the Wikipedia app's Places feature for a ``Place``.
public protocol WikipediaDeepLinkBuilding: Sendable {
    func makeURL(for place: Place) -> URL?
}

/// Constructs `wikipedia://places?lat=<degrees>&lon=<degrees>&name=<optional>` URLs
/// with locale-independent POSIX decimal formatting and RFC 3986 percent-encoding.
public struct WikipediaDeepLinkBuilder: WikipediaDeepLinkBuilding {
    private static let posixLocale = Locale(identifier: "en_US_POSIX")

    private let configuration: WikipediaDeepLinkConfiguration

    public init(configuration: WikipediaDeepLinkConfiguration = .default) {
        self.configuration = configuration
    }

    public func makeURL(for place: Place) -> URL? {
        guard Self.isValidScheme(configuration.scheme),
            Self.isValidHost(configuration.host)
        else {
            return nil
        }

        var components = URLComponents()
        components.scheme = configuration.scheme
        components.host = configuration.host

        var queryItems = [
            URLQueryItem(name: "lat", value: Self.formatCoordinate(place.coordinate.latitude)),
            URLQueryItem(name: "lon", value: Self.formatCoordinate(place.coordinate.longitude)),
        ]

        if let name = place.name {
            queryItems.append(URLQueryItem(name: "name", value: name))
        }

        components.queryItems = queryItems
        return components.url
    }

    private static func formatCoordinate(_ value: Double) -> String {
        let formatted = value.formatted(
            .number
                .locale(posixLocale)
                .grouping(.never)
                .precision(.fractionLength(0...7))
        )
        return formatted == "-0" ? "0" : formatted
    }

    /// Validates scheme syntax per RFC 3986 section 3.1: `ALPHA *( ALPHA / DIGIT / "+" / "-" / "." )`.
    private static func isValidScheme(_ scheme: String) -> Bool {
        guard let first = scheme.unicodeScalars.first, isASCIILetter(first) else {
            return false
        }
        return scheme.unicodeScalars.allSatisfy(isValidSchemeScalar)
    }

    private static func isValidHost(_ host: String) -> Bool {
        guard !host.isEmpty else {
            return false
        }
        return host.unicodeScalars.allSatisfy { scalar in
            !CharacterSet.whitespacesAndNewlines.contains(scalar)
                && scalar != "/"
                && scalar != "?"
                && scalar != "#"
                && scalar != "@"
                && scalar != ":"
        }
    }

    private static func isASCIILetter(_ scalar: Unicode.Scalar) -> Bool {
        ("A"..."Z").contains(scalar) || ("a"..."z").contains(scalar)
    }

    private static func isValidSchemeScalar(_ scalar: Unicode.Scalar) -> Bool {
        isASCIILetter(scalar)
            || ("0"..."9").contains(scalar)
            || scalar == "+"
            || scalar == "-"
            || scalar == "."
    }
}
