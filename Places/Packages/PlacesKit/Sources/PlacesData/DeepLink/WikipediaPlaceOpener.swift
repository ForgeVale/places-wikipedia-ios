import Foundation
import PlacesDomain

/// Opens a ``Place`` in the Wikipedia app using a ``WikipediaDeepLinkBuilding`` URL builder
/// and an injected ``URLOpening`` adapter.
public struct WikipediaPlaceOpener: PlaceOpening {
    private let urlBuilder: any WikipediaDeepLinkBuilding
    private let urlOpener: any URLOpening

    public init(
        urlBuilder: any WikipediaDeepLinkBuilding = WikipediaDeepLinkBuilder(),
        urlOpener: any URLOpening
    ) {
        self.urlBuilder = urlBuilder
        self.urlOpener = urlOpener
    }

    public func open(_ place: Place) async throws(PlaceOpenError) {
        guard let url = urlBuilder.makeURL(for: place) else {
            throw .invalidURL
        }

        let didOpen = await urlOpener.open(url)
        guard didOpen else {
            throw .cannotOpenApplication
        }
    }
}
