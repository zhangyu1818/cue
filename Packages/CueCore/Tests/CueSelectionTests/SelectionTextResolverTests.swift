import ApplicationServices
@testable import CueSelection
import CueShared
import Foundation
import Testing

struct SelectionTextResolverTests {
    @Test
    func joinsSelectedTextRangesWhenDirectSelectedTextIsMissing() {
        let range1 = TextSelectionRange(location: 0, length: 5)
        let range2 = TextSelectionRange(location: 10, length: 5)
        let client = StubAXClient(
            selectedText: nil,
            selectedRange: nil,
            selectedRanges: [range1, range2],
            stringsForRanges: [
                range1: "Hello",
                range2: "World"
            ]
        )
        let resolver = SelectionTextResolver()

        let resolution = resolver.resolve(
            element: AXUIElementCreateApplication(1),
            bundleID: "com.example.editor",
            capabilities: AppCapabilities(),
            client: client
        )

        #expect(resolution.text == "Hello\nWorld")
        #expect(resolution.primaryRange == range1)
        #expect(resolution.ranges == [range1, range2])
        #expect(resolution.source == .axSelectedTextRange)
    }

    @Test
    func usesTextMarkerAttributedStringWhenRangeExtractionFails() {
        let markerRange = StubAXClient.MarkerRange(id: "marker")
        let client = StubAXClient(
            selectedText: nil,
            selectedRange: nil,
            selectedRanges: [],
            stringsForRanges: [:],
            selectedTextMarkerRange: markerRange,
            attributedStringForTextMarkerRange: NSAttributedString(string: "Browser text")
        )
        let resolver = SelectionTextResolver()

        let resolution = resolver.resolve(
            element: AXUIElementCreateApplication(2),
            bundleID: "com.apple.Safari",
            capabilities: AppCapabilities(),
            client: client
        )

        #expect(resolution.text == "Browser text")
        #expect(resolution.source == .axTextMarkerRange)
    }
}
