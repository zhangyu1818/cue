import CueSelection
import CueShared
import Foundation
import Testing

struct SelectionMonitorStreamTests {
    @Test(.timeLimit(.minutes(1)))
    func asyncStreamEmitsSelectionEvents() async throws {
        let snapshot = SelectionSnapshot(
            sourceAppPID: 1,
            sourceBundleID: "com.example.app",
            capturedAt: Date(),
            selectedText: "hello",
            selectedRange: TextSelectionRange(location: 0, length: 5),
            anchorRect: .init(x: 0, y: 0, width: 10, height: 10),
            reliability: .reliable,
            textSource: .axSelectedText,
            anchorSource: .boundsForRange,
            anchorConfidence: .high
        )
        let reader = StubSnapshotReader(snapshot: snapshot)
        let monitor = await MainActor.run {
            AXSelectionObserver(
                snapshotReader: reader,
                workspaceNotificationCenter: NotificationCenter(),
                stabilizationDelay: .zero,
                enableSystemEventSources: false
            )
        }
        let stream = await MainActor.run { monitor.events() }

        try await confirmation("stream emits selection event") { confirm in
            let consumer = Task {
                for await event in stream {
                    #expect(event == .available(snapshot))
                    confirm()
                    break
                }
            }

            try await Task.sleep(for: .milliseconds(100))
            await MainActor.run { monitor.stop() }
            consumer.cancel()
            _ = await consumer.result
        }
    }
}
