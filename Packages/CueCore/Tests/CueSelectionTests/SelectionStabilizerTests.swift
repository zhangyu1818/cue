@testable import CueSelection
import CueShared
import Foundation
import Testing

struct SelectionStabilizerTests {
    @Test
    func emitsReliableSnapshotWhenBothSamplesAgree() throws {
        let snapshot = try SelectionSnapshot(
            sourceAppPID: 8,
            sourceBundleID: "com.apple.TextEdit",
            capturedAt: Date(),
            selectedText: "stable",
            selectedRange: TextSelectionRange(location: 0, length: 6),
            anchorRect: .init(x: 10, y: 10, width: 30, height: 12),
            reliability: .reliable,
            textSource: .axSelectedText,
            anchorSource: .boundsForRange,
            anchorConfidence: .high,
            gestureID: SelectionGestureID(rawValue: #require(UUID(uuidString: "22222222-2222-2222-2222-222222222222")))
        )

        let stabilizer = SelectionStabilizer()
        let event = stabilizer.event(
            from: snapshot,
            confirmedBy: snapshot,
            lastDelivered: nil
        )

        #expect(event == .available(snapshot))
    }

    @Test
    func suppressesDuplicateFingerprint() throws {
        let snapshot = try SelectionSnapshot(
            sourceAppPID: 8,
            sourceBundleID: "com.apple.TextEdit",
            capturedAt: Date(),
            selectedText: "stable",
            selectedRange: TextSelectionRange(location: 0, length: 6),
            anchorRect: .init(x: 10, y: 10, width: 30, height: 12),
            reliability: .reliable,
            textSource: .axSelectedText,
            anchorSource: .boundsForRange,
            anchorConfidence: .high,
            gestureID: SelectionGestureID(rawValue: #require(UUID(uuidString: "22222222-2222-2222-2222-222222222222")))
        )

        let stabilizer = SelectionStabilizer()
        let fingerprint = SelectionFingerprint(snapshot: snapshot)
        let event = stabilizer.event(
            from: snapshot,
            confirmedBy: snapshot,
            lastDelivered: fingerprint
        )

        #expect(event == nil)
    }

    @Test
    func emitsInvalidationWhenSamplesDisagree() {
        let first = SelectionSnapshot(
            sourceAppPID: 8,
            sourceBundleID: "com.apple.TextEdit",
            capturedAt: Date(),
            selectedText: "one",
            selectedRange: TextSelectionRange(location: 0, length: 3),
            anchorRect: .init(x: 10, y: 10, width: 30, height: 12),
            reliability: .reliable,
            textSource: .axSelectedText,
            anchorSource: .boundsForRange,
            anchorConfidence: .high
        )
        let second = SelectionSnapshot(
            sourceAppPID: 8,
            sourceBundleID: "com.apple.TextEdit",
            capturedAt: Date(),
            selectedText: "two",
            selectedRange: TextSelectionRange(location: 0, length: 3),
            anchorRect: .init(x: 10, y: 10, width: 30, height: 12),
            reliability: .reliable,
            textSource: .axSelectedText,
            anchorSource: .boundsForRange,
            anchorConfidence: .high
        )

        let stabilizer = SelectionStabilizer()
        let event = stabilizer.event(
            from: first,
            confirmedBy: second,
            lastDelivered: nil
        )

        #expect(event == .invalidated(.stabilizationFailed))
    }
}
