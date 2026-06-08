@testable import CueSelection
import CueShared
import Foundation
import Testing

struct AXSelectionObserverTests {
    @Test(.timeLimit(.minutes(1)))
    func startAndStreamCanCoexist() async throws {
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
        let observer = await MainActor.run {
            AXSelectionObserver(
                snapshotReader: reader,
                workspaceNotificationCenter: NotificationCenter(),
                stabilizationDelay: .zero,
                enableSystemEventSources: false
            )
        }
        let stream = await MainActor.run { observer.events() }
        await MainActor.run {
            observer.start { _ in }
        }

        try await confirmation("handler and stream can coexist") { confirm in
            let consumer = Task {
                for await event in stream {
                    #expect(event == .available(snapshot))
                    confirm()
                    break
                }
            }

            try await Task.sleep(for: .milliseconds(100))
            await MainActor.run { observer.stop() }
            consumer.cancel()
            _ = await consumer.result
        }
    }
}

@Suite("AXSelectionObserver drag gesture")
struct AXSelectionObserverDragGestureTests {
    @Test("A click with no movement is not a drag selection")
    func clickWithoutMovement() {
        let point = CGPoint(x: 100, y: 200)

        #expect(!AXSelectionObserver.isDragSelection(from: point, to: point))
    }

    @Test("Sub-threshold jitter is not a drag selection")
    func subThresholdJitter() {
        #expect(
            !AXSelectionObserver.isDragSelection(
                from: CGPoint(x: 100, y: 200),
                to: CGPoint(x: 102, y: 201)
            )
        )
    }

    @Test("Movement at the threshold counts as a drag selection")
    func movementAtThreshold() {
        let start = CGPoint(x: 100, y: 200)
        let end = CGPoint(x: 100 + AXSelectionObserver.dragSelectionThreshold, y: 200)

        #expect(AXSelectionObserver.isDragSelection(from: start, to: end))
    }

    @Test("A clear drag counts as a drag selection")
    func clearDrag() {
        #expect(
            AXSelectionObserver.isDragSelection(
                from: CGPoint(x: 100, y: 200),
                to: CGPoint(x: 160, y: 248)
            )
        )
    }
}
