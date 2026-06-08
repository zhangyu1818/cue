import CueSelection
import CueShared
import Foundation
import Testing

struct SelectionSnapshotReaderTests {
    @Test
    func mapsComponentsIntoReliableSnapshot() {
        let reader = AXSelectionSnapshotReader(
            authorization: AXAuthorization(now: Date.init),
            reliabilityPolicy: SelectionReliabilityPolicy(),
            now: { Date(timeIntervalSince1970: 42) }
        )

        let snapshot = reader.makeSnapshot(
            from: SelectionSnapshotComponents(
                selectedText: "Hello",
                selectedRange: TextSelectionRange(location: 0, length: 5),
                anchorRect: .init(x: 10, y: 10, width: 20, height: 20),
                isTrusted: true
            ),
            sourceAppPID: 7,
            sourceBundleID: "com.example.app"
        )

        #expect(snapshot.reliability == .reliable)
        #expect(snapshot.selectedText == "Hello")
        #expect(snapshot.sourceAppPID == 7)
    }
}
