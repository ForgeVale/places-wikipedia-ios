import Testing

@testable import PlacesApp

@Suite("CustomCoordinatesFormView sign toggle")
struct CoordinateSignToggleTests {
    @Test("Prepends minus to positive coordinate strings including Dutch decimal commas")
    func prependsMinusToPositiveValue() {
        #expect(CustomCoordinatesFormView.toggledSign(for: "3.7495") == "-3.7495")
        #expect(CustomCoordinatesFormView.toggledSign(for: "52,3547") == "-52,3547")
        #expect(CustomCoordinatesFormView.toggledSign(for: "  4.8339  ") == "-4.8339")
    }

    @Test("Removes leading ASCII or Unicode minus signs")
    func removesLeadingMinus() {
        #expect(CustomCoordinatesFormView.toggledSign(for: "-3.7495") == "3.7495")
        #expect(CustomCoordinatesFormView.toggledSign(for: "- 3.7495") == "3.7495")
        #expect(CustomCoordinatesFormView.toggledSign(for: "\u{2212}3.7495") == "3.7495")
        #expect(CustomCoordinatesFormView.toggledSign(for: "-") == "")
        #expect(CustomCoordinatesFormView.toggledSign(for: "\u{2212}") == "")
    }

    @Test("Handles empty strings and explicit plus signs cleanly")
    func handlesEmptyAndPlusPrefix() {
        #expect(CustomCoordinatesFormView.toggledSign(for: "") == "-")
        #expect(CustomCoordinatesFormView.toggledSign(for: "   ") == "-")
        #expect(CustomCoordinatesFormView.toggledSign(for: "+52.3547") == "-52.3547")
        #expect(CustomCoordinatesFormView.toggledSign(for: "+ 52.3547") == "-52.3547")
        #expect(CustomCoordinatesFormView.toggledSign(for: "+") == "-")
    }
}
