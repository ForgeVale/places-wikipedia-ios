import Foundation
import PlacesDomain

/// Fetches and maps remote places from a JSON endpoint into validated domain models.
public struct RemotePlacesRepository: PlacesRepository {
    private let client: any HTTPClient
    private let endpointURL: URL?
    private let timeoutInterval: TimeInterval

    public init(
        client: any HTTPClient = URLSessionHTTPClient(),
        endpointURL: URL? = PlacesEndpoint.defaultLocationsURL,
        timeoutInterval: TimeInterval = 15
    ) {
        self.client = client
        self.endpointURL = endpointURL
        self.timeoutInterval = timeoutInterval
    }

    public func fetchPlaces() async throws(PlacesLoadError) -> [Place] {
        if Task.isCancelled {
            throw .cancelled
        }

        guard let url = endpointURL else {
            throw .invalidResponse
        }

        let request = URLRequest(
            url: url,
            cachePolicy: .reloadIgnoringLocalCacheData,
            timeoutInterval: timeoutInterval
        )
        let (data, response) = try await executeRequest(request)

        guard let httpResponse = response as? HTTPURLResponse else {
            throw .invalidResponse
        }

        guard (200...299).contains(httpResponse.statusCode) else {
            throw .serverError(statusCode: httpResponse.statusCode)
        }

        let dto = try decodeResponse(from: data)
        return mapPlaces(from: dto.locations)
    }

    private func executeRequest(_ request: URLRequest) async throws(PlacesLoadError) -> (Data, URLResponse) {
        do {
            return try await client.data(for: request)
        } catch is CancellationError {
            throw .cancelled
        } catch let urlError as URLError {
            throw mapURLError(urlError)
        } catch {
            throw .unknown
        }
    }

    private func mapURLError(_ error: URLError) -> PlacesLoadError {
        switch error.code {
        case .cancelled:
            return .cancelled
        case .notConnectedToInternet,
            .networkConnectionLost,
            .timedOut,
            .cannotFindHost,
            .cannotConnectToHost,
            .dnsLookupFailed,
            .dataNotAllowed,
            .internationalRoamingOff:
            return .networkUnavailable
        default:
            return .unknown
        }
    }

    private func decodeResponse(from data: Data) throws(PlacesLoadError) -> LocationsResponseDTO {
        do {
            return try JSONDecoder().decode(LocationsResponseDTO.self, from: data)
        } catch {
            throw .decodingFailed
        }
    }

    private func mapPlaces(from dtos: [LocationDTO]) -> [Place] {
        let validPlaces = dtos.compactMap { dto -> Place? in
            guard let latitude = dto.lat,
                let longitude = dto.long,
                let coordinate = try? Coordinate(latitude: latitude, longitude: longitude)
            else {
                return nil
            }
            return Place(name: dto.name, coordinate: coordinate)
        }

        return PlaceIDDisambiguator.disambiguate(validPlaces)
    }
}
