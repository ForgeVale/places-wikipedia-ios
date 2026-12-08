#if DEBUG
    import Foundation
    import PlacesData
    import PlacesDomain
    import PlacesPresentation

    /// Deterministic offline fixtures injected only when launching with `--uitesting` in Debug builds.
    nonisolated enum UITestingFixtures {
        static let launchArgument = "--uitesting"

        static var isEnabled: Bool {
            ProcessInfo.processInfo.arguments.contains(launchArgument)
        }

        @MainActor
        static func makeContainer() -> AppContainer {
            let posixLocale = Locale(identifier: "en_US_POSIX")
            return AppContainer(
                placesRepository: StubPlacesRepository(places: samplePlaces),
                locationSearchService: StubLocationSearchService(candidates: sampleSearchCandidates),
                urlOpener: StubURLOpener(),
                coordinateFormatter: CoordinateFormatter(locale: posixLocale),
                errorMapper: ErrorMessageMapper(locale: posixLocale),
                searchDebounceDuration: .zero
            )
        }

        private static let samplePlaces: [Place] = [
            makePlace(name: "Amsterdam", latitude: 52.3547498, longitude: 4.8339215),
            makePlace(name: "Mumbai", latitude: 19.0823998, longitude: 72.8111468),
            makePlace(name: "Copenhagen", latitude: 55.6713442, longitude: 12.523785),
            makePlace(name: nil, latitude: 40.4380638, longitude: -3.7495758),
        ].compactMap { $0 }

        private static let sampleSearchCandidates: [Place] = [
            makePlace(
                name: "Rijksmuseum",
                subtitle: "Amsterdam, Netherlands",
                latitude: 52.3600,
                longitude: 4.8852
            ),
            makePlace(
                name: "Dam Square",
                subtitle: "Amsterdam, Netherlands",
                latitude: 52.3731,
                longitude: 4.8926
            ),
            makePlace(
                name: "Eiffel Tower",
                subtitle: "Paris, France",
                latitude: 48.8584,
                longitude: 2.2945
            ),
        ].compactMap { $0 }

        private static func makePlace(
            name: String?,
            subtitle: String? = nil,
            latitude: Double,
            longitude: Double
        ) -> Place? {
            guard let coordinate = try? Coordinate(latitude: latitude, longitude: longitude) else {
                return nil
            }
            return Place(name: name, subtitle: subtitle, coordinate: coordinate)
        }
    }

    private nonisolated struct StubPlacesRepository: PlacesRepository {
        let places: [Place]

        func fetchPlaces() async throws(PlacesLoadError) -> [Place] {
            places
        }
    }

    private nonisolated struct StubLocationSearchService: LocationSearching {
        let candidates: [Place]

        func search(query: String) async throws(LocationSearchError) -> [Place] {
            let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                throw .emptyQuery
            }

            return candidates.filter { place in
                let matchesName = place.name?.localizedCaseInsensitiveContains(trimmed) ?? false
                let matchesSubtitle = place.subtitle?.localizedCaseInsensitiveContains(trimmed) ?? false
                return matchesName || matchesSubtitle
            }
        }
    }

    private nonisolated struct StubURLOpener: URLOpening {
        func open(_ url: URL) async -> Bool {
            true
        }
    }
#endif
