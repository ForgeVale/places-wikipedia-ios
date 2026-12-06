import Foundation

/// Centralizes endpoint constants for fetching remote places data.
public enum PlacesEndpoint: Sendable {
    public static let defaultLocationsURLString =
        "https://raw.githubusercontent.com/abnamrocoesd/assignment-ios/main/locations.json"

    public static let defaultLocationsURL: URL? = URL(string: defaultLocationsURLString)
}
