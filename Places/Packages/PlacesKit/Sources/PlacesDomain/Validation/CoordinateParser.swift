/// Parses and validates user-entered coordinate strings, supporting both `.` and `,`
/// decimal separators as well as Unicode minus signs (`−`).
public struct CoordinateParser: Sendable {
    public init() {}

    public func parseLatitude(_ rawValue: String) -> Result<Double, CoordinateFieldError> {
        parseValue(rawValue, range: Coordinate.latitudeRange)
    }

    public func parseLongitude(_ rawValue: String) -> Result<Double, CoordinateFieldError> {
        parseValue(rawValue, range: Coordinate.longitudeRange)
    }

    public func parse(
        latitude rawLatitude: String,
        longitude rawLongitude: String
    ) -> Result<Coordinate, CustomCoordinateValidationError> {
        let latResult = parseLatitude(rawLatitude)
        let lonResult = parseLongitude(rawLongitude)

        if case .success(let latitude) = latResult, case .success(let longitude) = lonResult {
            return .success(Coordinate(validatedLatitude: latitude, validatedLongitude: longitude))
        }

        return .failure(
            CustomCoordinateValidationError(
                latitudeError: latResult.failureError,
                longitudeError: lonResult.failureError
            )
        )
    }

    private func parseValue(
        _ rawValue: String,
        range: ClosedRange<Double>
    ) -> Result<Double, CoordinateFieldError> {
        let trimmed = rawValue.trimmed
        guard !trimmed.isEmpty else {
            return .failure(.empty)
        }

        guard let canonical = normalizeDecimalString(trimmed),
            let value = Double(canonical),
            value.isFinite
        else {
            return .failure(.invalidNumber)
        }

        guard range.contains(value) else {
            return .failure(.outOfRange(min: range.lowerBound, max: range.upperBound))
        }

        return .success(value == 0 ? 0 : value)
    }

    /// Normalizes Unicode minus (`−`) and European comma decimals, rejecting mixed or repeated separators.
    private func normalizeDecimalString(_ input: String) -> String? {
        let normalizedSign = String(input.map { $0 == "\u{2212}" ? "-" : $0 })
        let separatorCount = normalizedSign.count { $0 == "." || $0 == "," }
        guard separatorCount <= 1 else {
            return nil
        }

        return String(normalizedSign.map { $0 == "," ? "." : $0 })
    }
}

extension Result {
    fileprivate var failureError: Failure? {
        if case .failure(let error) = self { return error }
        return nil
    }
}
