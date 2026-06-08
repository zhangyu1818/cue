import ApplicationServices
@testable import CueSelection
import CueShared
import Foundation
import Testing

struct SelectionAnchorResolverTests {
    @Test
    func prefersTextMarkerBoundsOverRangeBounds() {
        let range = TextSelectionRange(location: 0, length: 5)
        let markerRange = StubAXClient.MarkerRange(id: "marker")
        let client = StubAXClient(
            selectedText: "Hello",
            selectedRange: range,
            selectedRanges: [range],
            stringsForRanges: [range: "Hello"],
            boundsForRanges: [range: CGRect(x: 20, y: 30, width: 40, height: 10)],
            selectedTextMarkerRange: markerRange,
            boundsForTextMarkerRange: CGRect(x: 10, y: 10, width: 100, height: 20)
        )
        let resolver = SelectionAnchorResolver()
        let text = SelectionTextResolution(
            text: "Hello",
            primaryRange: range,
            ranges: [range],
            source: .axSelectedTextRange
        )

        let resolution = resolver.resolve(
            element: AXUIElementCreateApplication(1),
            textResolution: text,
            preferredMouseAXPoint: nil,
            capabilities: AppCapabilities(),
            client: client
        )

        #expect(resolution.rect == CGRect(x: 10, y: 10, width: 100, height: 20))
        #expect(resolution.source == .textMarkerBounds)
        #expect(resolution.confidence == .high)
    }

    @Test
    func fallsBackToMousePointWhenAXCannotProduceBounds() {
        let client = StubAXClient()
        let resolver = SelectionAnchorResolver()
        let text = SelectionTextResolution(
            text: "Hello",
            primaryRange: nil,
            ranges: [],
            source: .unknown
        )

        let resolution = resolver.resolve(
            element: AXUIElementCreateApplication(1),
            textResolution: text,
            preferredMouseAXPoint: CGPoint(x: 300, y: 400),
            capabilities: AppCapabilities(),
            client: client
        )

        #expect(resolution.rect == CGRect(x: 299, y: 390, width: 2, height: 12))
        #expect(resolution.source == .mousePoint)
        #expect(resolution.confidence == .low)
    }

    @Test
    func elementFrameFallsBackToMousePointWhenMouseUpPointExists() {
        let client = StubAXClient(
            elementPosition: CGPoint(x: 10, y: 20),
            elementSize: CGSize(width: 700, height: 400)
        )
        let resolver = SelectionAnchorResolver()
        let text = SelectionTextResolution(
            text: "Hello",
            primaryRange: nil,
            ranges: [],
            source: .unknown
        )

        let resolution = resolver.resolve(
            element: AXUIElementCreateApplication(1),
            textResolution: text,
            preferredMouseAXPoint: CGPoint(x: 320, y: 500),
            capabilities: AppCapabilities(),
            client: client
        )

        #expect(resolution.rect == CGRect(x: 319, y: 490, width: 2, height: 12))
        #expect(resolution.source == .mousePoint)
        #expect(resolution.confidence == .low)
    }

    @Test
    func rejectsLargeElementFrameWithoutMousePoint() {
        let client = StubAXClient(
            elementPosition: CGPoint(x: 10, y: 20),
            elementSize: CGSize(width: 700, height: 400)
        )
        let resolver = SelectionAnchorResolver()
        let text = SelectionTextResolution(
            text: "Hello",
            primaryRange: nil,
            ranges: [],
            source: .unknown
        )

        let resolution = resolver.resolve(
            element: AXUIElementCreateApplication(1),
            textResolution: text,
            preferredMouseAXPoint: nil,
            capabilities: AppCapabilities(),
            client: client
        )

        #expect(resolution.rect == nil)
        #expect(resolution.source == .unknown)
        #expect(resolution.confidence == .low)
    }

    @Test
    func keepsCompactElementFrameWhenMousePointIsUnavailable() {
        let client = StubAXClient(
            elementPosition: CGPoint(x: 10, y: 20),
            elementSize: CGSize(width: 160, height: 40)
        )
        let resolver = SelectionAnchorResolver()
        let text = SelectionTextResolution(
            text: "Hello",
            primaryRange: nil,
            ranges: [],
            source: .unknown
        )

        let resolution = resolver.resolve(
            element: AXUIElementCreateApplication(1),
            textResolution: text,
            preferredMouseAXPoint: nil,
            capabilities: AppCapabilities(),
            client: client
        )

        #expect(resolution.rect == CGRect(x: 10, y: 20, width: 160, height: 40))
        #expect(resolution.source == .elementFrame)
        #expect(resolution.confidence == .medium)
    }
}
