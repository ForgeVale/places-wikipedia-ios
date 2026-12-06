import PlacesDomain

/// Ensures every ``Place`` in a collection has a distinct `id` so UI lists never
/// encounter duplicate-identity warnings when an upstream source returns repeated entries.
enum PlaceIDDisambiguator {
    static func disambiguate(_ places: [Place]) -> [Place] {
        var seenCounts: [String: Int] = [:]
        seenCounts.reserveCapacity(places.count)

        return places.map { place in
            let occurrence = (seenCounts[place.id] ?? 0) + 1
            seenCounts[place.id] = occurrence

            guard occurrence > 1 else {
                return place
            }

            return Place(
                id: "\(place.id)#\(occurrence)",
                name: place.name,
                subtitle: place.subtitle,
                coordinate: place.coordinate
            )
        }
    }
}
