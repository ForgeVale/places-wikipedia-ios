extension String {
    /// Trims leading and trailing whitespace and newline characters without requiring Foundation.
    var trimmed: String {
        var start = startIndex
        while start < endIndex, self[start].isWhitespace || self[start].isNewline {
            start = index(after: start)
        }

        var end = endIndex
        while end > start {
            let previous = index(before: end)
            if self[previous].isWhitespace || self[previous].isNewline {
                end = previous
            } else {
                break
            }
        }

        return String(self[start..<end])
    }

    /// Returns the trimmed string, or `nil` when blank.
    var trimmedNonEmpty: String? {
        let value = trimmed
        return value.isEmpty ? nil : value
    }
}
