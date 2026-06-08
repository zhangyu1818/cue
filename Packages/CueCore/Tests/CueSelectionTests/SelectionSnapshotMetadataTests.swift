import CueShared
import Foundation
import Testing

struct SelectionSnapshotMetadataTests {
    @Test
    func derivesFallbackFlagsFromSources() throws {
        let snapshot = try SelectionSnapshot(
            sourceAppPID: 99,
            sourceBundleID: "com.example.browser",
            capturedAt: Date(),
            selectedText: "hello",
            selectedRange: TextSelectionRange(location: 0, length: 5),
            anchorRect: .init(x: 12, y: 12, width: 1, height: 1),
            reliability: .reliable,
            textSource: .commandCopy,
            anchorSource: .mousePoint,
            anchorConfidence: .low,
            gestureID: SelectionGestureID(rawValue: #require(UUID(uuidString: "11111111-1111-1111-1111-111111111111")))
        )

        #expect(snapshot.isFallbackText)
        #expect(snapshot.isFallbackAnchor)
        #expect(snapshot.anchorConfidence == .low)
        #expect(snapshot.gestureID.rawValue.uuidString == "11111111-1111-1111-1111-111111111111")
    }

    @Test
    func marksPrimaryAXSourcesAsNonFallback() {
        let snapshot = SelectionSnapshot(
            sourceAppPID: 7,
            sourceBundleID: "com.apple.TextEdit",
            capturedAt: Date(),
            selectedText: "hello",
            selectedRange: TextSelectionRange(location: 0, length: 5),
            anchorRect: .init(x: 10, y: 10, width: 40, height: 20),
            reliability: .reliable,
            textSource: .axSelectedText,
            anchorSource: .textMarkerBounds,
            anchorConfidence: .high
        )

        #expect(!snapshot.isFallbackText)
        #expect(!snapshot.isFallbackAnchor)
    }
}
