@testable import CueSelection
import CueShared
import Foundation
import Testing

private final class ConfigurableSnapshotReader: SelectionSnapshotReading, @unchecked Sendable {
    var snapshot: SelectionSnapshot

    init(snapshot: SelectionSnapshot) {
        self.snapshot = snapshot
    }

    func readCurrentSelection(request: SelectionReadRequest) -> SelectionSnapshot {
        snapshot
    }
}

private struct StubClipboardFallback: ClipboardSelectionResolving {
    let text: String?
    func readSelection() async -> ClipboardSelectionResult? {
        guard let text else {
            return nil
        }
        return ClipboardSelectionResult(text: text, source: .commandCopy)
    }
}

@MainActor
private final class SnapshotRecorder {
    private(set) var events: [SelectionSnapshot] = []

    func record(_ snapshot: SelectionSnapshot) {
        events.append(snapshot)
    }

    func clear() {
        events.removeAll()
    }
}

@MainActor
@Suite(.serialized)
struct ClipboardFallbackGuardTests {
    private func makeEmptySnapshot(
        pid: Int32 = 123,
        bundleID: String = "com.google.Chrome"
    ) -> SelectionSnapshot {
        SelectionSnapshot(
            sourceAppPID: pid,
            sourceBundleID: bundleID,
            capturedAt: Date(),
            selectedText: "",
            selectedRange: nil,
            anchorRect: nil,
            reliability: .missingText
        )
    }

    private func makeTextSnapshot(
        text: String = "hello",
        pid: Int32 = 456,
        bundleID: String = "com.apple.TextEdit"
    ) -> SelectionSnapshot {
        SelectionSnapshot(
            sourceAppPID: pid,
            sourceBundleID: bundleID,
            capturedAt: Date(),
            selectedText: text,
            selectedRange: TextSelectionRange(location: 0, length: text.count),
            anchorRect: .init(x: 100, y: 100, width: 50, height: 14),
            reliability: .reliable
        )
    }

    @Test
    func clipboardFallbackSuppressesSubsequentEmptyAXRefresh() async throws {
        let reader = ConfigurableSnapshotReader(snapshot: makeEmptySnapshot())
        let clipboard = StubClipboardFallback(text: "Hello World")
        let recorder = SnapshotRecorder()

        let observer = AXSelectionObserver(
            snapshotReader: reader,
            clipboardFallback: clipboard,
            workspaceNotificationCenter: NotificationCenter(),
            mouseUpPollingDelay: .milliseconds(10),
            stabilizationDelay: .zero,
            enableSystemEventSources: false
        )
        defer { observer.stop() }

        observer.start { snapshot in
            recorder.record(snapshot)
        }

        try await Task.sleep(for: .milliseconds(20))
        recorder.clear()

        observer.refreshWithFallback(mouseAXPoint: CGPoint(x: 100, y: 100))
        try await Task.sleep(for: .milliseconds(50))

        let eventsAfterFallback = recorder.events
        #expect(eventsAfterFallback.count == 1, "Should emit exactly one enhanced snapshot")
        #expect(eventsAfterFallback.last?.selectedText == "Hello World")
        #expect(eventsAfterFallback.last?.reliability == .reliable)

        observer.refresh()
        try await Task.sleep(for: .milliseconds(10))

        let eventsAfterRefresh = recorder.events
        #expect(eventsAfterRefresh.count == 1, "Empty AX refresh must be suppressed by clipboard guard")
    }

    @Test
    func clipboardGuardClearsWhenAXReturnsText() async throws {
        let reader = ConfigurableSnapshotReader(snapshot: makeEmptySnapshot())
        let clipboard = StubClipboardFallback(text: "Hello World")
        let recorder = SnapshotRecorder()

        let observer = AXSelectionObserver(
            snapshotReader: reader,
            clipboardFallback: clipboard,
            workspaceNotificationCenter: NotificationCenter(),
            mouseUpPollingDelay: .milliseconds(10),
            stabilizationDelay: .zero,
            enableSystemEventSources: false
        )
        defer { observer.stop() }

        observer.start { snapshot in
            recorder.record(snapshot)
        }
        try await Task.sleep(for: .milliseconds(20))
        recorder.clear()

        observer.refreshWithFallback(mouseAXPoint: CGPoint(x: 100, y: 100))
        try await Task.sleep(for: .milliseconds(50))

        reader.snapshot = makeTextSnapshot()

        observer.refresh()
        try await Task.sleep(for: .milliseconds(10))

        let events = recorder.events
        #expect(events.count == 2, "Guard should clear when AX returns text, allowing emit")
        #expect(events.last?.selectedText == "hello")
    }

    @Test
    func clipboardGuardDoesNotSuppressDifferentAppPID() async throws {
        let reader = ConfigurableSnapshotReader(snapshot: makeEmptySnapshot(pid: 123))
        let clipboard = StubClipboardFallback(text: "Hello World")
        let recorder = SnapshotRecorder()

        let observer = AXSelectionObserver(
            snapshotReader: reader,
            clipboardFallback: clipboard,
            workspaceNotificationCenter: NotificationCenter(),
            mouseUpPollingDelay: .milliseconds(10),
            stabilizationDelay: .zero,
            enableSystemEventSources: false
        )
        defer { observer.stop() }

        observer.start { snapshot in
            recorder.record(snapshot)
        }
        try await Task.sleep(for: .milliseconds(20))
        recorder.clear()

        observer.refreshWithFallback(mouseAXPoint: CGPoint(x: 100, y: 100))
        try await Task.sleep(for: .milliseconds(50))

        reader.snapshot = makeEmptySnapshot(pid: 999, bundleID: "com.apple.Safari")

        observer.refresh()
        try await Task.sleep(for: .milliseconds(10))

        let events = recorder.events
        #expect(events.count == 1)
    }

    @Test
    func refreshEmitsNormallyWithoutClipboardGuard() async throws {
        let reader = ConfigurableSnapshotReader(snapshot: makeEmptySnapshot())
        let clipboard = StubClipboardFallback(text: nil)
        let recorder = SnapshotRecorder()

        let observer = AXSelectionObserver(
            snapshotReader: reader,
            clipboardFallback: clipboard,
            workspaceNotificationCenter: NotificationCenter(),
            mouseUpPollingDelay: .milliseconds(10),
            stabilizationDelay: .zero,
            enableSystemEventSources: false
        )
        defer { observer.stop() }

        observer.start { snapshot in
            recorder.record(snapshot)
        }
        try await Task.sleep(for: .milliseconds(20))
        recorder.clear()

        observer.refresh()
        try await Task.sleep(for: .milliseconds(10))

        let events = recorder.events
        #expect(events.count == 1, "Without clipboard guard, refresh should emit normally")
        #expect(events.first?.selectedText == "")
    }

    @Test
    func stopClearsClipboardGuard() async throws {
        let reader = ConfigurableSnapshotReader(snapshot: makeEmptySnapshot())
        let clipboard = StubClipboardFallback(text: "Hello World")
        let recorder = SnapshotRecorder()

        let observer = AXSelectionObserver(
            snapshotReader: reader,
            clipboardFallback: clipboard,
            workspaceNotificationCenter: NotificationCenter(),
            mouseUpPollingDelay: .milliseconds(10),
            stabilizationDelay: .zero,
            enableSystemEventSources: false
        )
        defer { observer.stop() }

        observer.start { snapshot in
            recorder.record(snapshot)
        }
        try await Task.sleep(for: .milliseconds(20))
        recorder.clear()

        observer.refreshWithFallback(mouseAXPoint: CGPoint(x: 100, y: 100))
        try await Task.sleep(for: .milliseconds(50))

        observer.stop()
        observer.start { snapshot in
            recorder.record(snapshot)
        }
        try await Task.sleep(for: .milliseconds(20))
        recorder.clear()

        observer.refresh()
        try await Task.sleep(for: .milliseconds(10))

        let events = recorder.events
        #expect(events.count == 1, "After stop, guard should be cleared and empty refresh should emit")
    }
}
