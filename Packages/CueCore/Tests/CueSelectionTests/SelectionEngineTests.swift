@testable import CueSelection
import CueShared
import Foundation
import Testing

struct SelectionEngineTests {
    @Test
    func mouseUpUsesClipboardFallbackAfterStableEmptySnapshots() async {
        let reader = SequenceSnapshotReader(
            snapshots: [
                Self.emptySnapshot(pid: 9, bundleID: "com.google.Chrome"),
                Self.emptySnapshot(pid: 9, bundleID: "com.google.Chrome")
            ]
        )
        let engine = SelectionEngine(
            snapshotReader: reader,
            clipboardResolver: StubClipboardResolver(
                result: ClipboardSelectionResult(text: "Hello", source: .commandCopy)
            ),
            stabilizationDelay: .zero
        )

        let event = await engine.handle(.mouseUp(CGPoint(x: 100, y: 120)))

        guard case let .available(snapshot)? = event else {
            Issue.record("expected available event from clipboard fallback, got \(String(describing: event))")
            return
        }

        #expect(snapshot.selectedText == "Hello")
        #expect(snapshot.textSource == .commandCopy)
        #expect(snapshot.anchorSource == .mousePoint)
        #expect(snapshot.anchorConfidence == .low)
    }

    @Test
    func stableEmptySnapshotInvalidatesClearedSelectionAfterDeliveredSelection() async {
        let reader = SequenceSnapshotReader(
            snapshots: [
                Self.reliableSnapshot(),
                Self.reliableSnapshot(),
                Self.emptySnapshot(),
                Self.emptySnapshot()
            ]
        )
        let engine = SelectionEngine(
            snapshotReader: reader,
            clipboardResolver: StubClipboardResolver(result: nil),
            stabilizationDelay: .zero
        )

        let first = await engine.handle(.manualRefresh)
        let second = await engine.handle(.manualRefresh)

        #expect(first == .available(Self.reliableSnapshot()))
        #expect(second == .invalidated(.selectionCleared))
    }

    @Test
    func frontmostAppChangeInvalidatesActiveSelection() async {
        let reader = SequenceSnapshotReader(
            snapshots: [
                Self.reliableSnapshot(),
                Self.reliableSnapshot()
            ]
        )
        let engine = SelectionEngine(
            snapshotReader: reader,
            clipboardResolver: StubClipboardResolver(result: nil),
            stabilizationDelay: .zero
        )

        _ = await engine.handle(.manualRefresh)
        let event = await engine.handle(.frontmostAppChanged)

        #expect(event == .invalidated(.frontmostAppChanged))
    }

    @Test
    func clipboardGuardDoesNotSuppressDifferentPIDInEngine() async {
        let reader = SequenceSnapshotReader(
            snapshots: [
                Self.emptySnapshot(pid: 123, bundleID: "com.google.Chrome"),
                Self.emptySnapshot(pid: 123, bundleID: "com.google.Chrome"),
                Self.emptySnapshot(pid: 123, bundleID: "com.google.Chrome"),
                Self.emptySnapshot(pid: 999, bundleID: "com.apple.Safari"),
                Self.emptySnapshot(pid: 999, bundleID: "com.apple.Safari")
            ]
        )
        let engine = SelectionEngine(
            snapshotReader: reader,
            clipboardResolver: StubClipboardResolver(
                result: ClipboardSelectionResult(text: "Hello", source: .commandCopy)
            ),
            stabilizationDelay: .zero
        )

        _ = await engine.handle(.mouseUp(CGPoint(x: 100, y: 120)))
        let event = await engine.handle(.manualRefresh)

        #expect(event == .invalidated(.selectionCleared))
    }

    @Test
    func clipboardFallbackUsesMousePointWhenAXOnlyProvidesElementFrame() async {
        let reader = SequenceSnapshotReader(
            snapshots: [
                Self.emptySnapshot(
                    pid: 9,
                    bundleID: "com.openai.atlas",
                    anchorRect: CGRect(x: 20, y: 30, width: 700, height: 300),
                    anchorSource: .elementFrame,
                    anchorConfidence: .medium
                ),
                Self.emptySnapshot(
                    pid: 9,
                    bundleID: "com.openai.atlas",
                    anchorRect: CGRect(x: 20, y: 30, width: 700, height: 300),
                    anchorSource: .elementFrame,
                    anchorConfidence: .medium
                )
            ]
        )
        let engine = SelectionEngine(
            snapshotReader: reader,
            clipboardResolver: StubClipboardResolver(
                result: ClipboardSelectionResult(text: "Hello", source: .commandCopy)
            ),
            stabilizationDelay: .zero
        )

        let event = await engine.handle(.mouseUp(CGPoint(x: 400, y: 500)))

        guard case let .available(snapshot)? = event else {
            Issue.record("expected available event from clipboard fallback, got \(String(describing: event))")
            return
        }

        #expect(snapshot.anchorRect == CGRect(x: 399, y: 490, width: 2, height: 12))
        #expect(snapshot.anchorSource == .mousePoint)
        #expect(snapshot.anchorConfidence == .low)
    }

    @Test
    func clipboardFallbackCancelsWhenSourcePIDChangesBeforeDelivery() async {
        let reader = SequenceSnapshotReader(
            snapshots: [
                Self.emptySnapshot(pid: 123, bundleID: "com.openai.atlas"),
                Self.emptySnapshot(pid: 123, bundleID: "com.openai.atlas"),
                Self.emptySnapshot(pid: 999, bundleID: "com.apple.TextEdit")
            ]
        )
        let engine = SelectionEngine(
            snapshotReader: reader,
            clipboardResolver: StubClipboardResolver(
                result: ClipboardSelectionResult(text: "Hello", source: .commandCopy)
            ),
            stabilizationDelay: .zero
        )

        let event = await engine.handle(.mouseUp(CGPoint(x: 100, y: 120)))

        #expect(event == nil)
    }

    @Test
    func explicitDismissClearsClipboardGuardForSameBrowserPID() async {
        let reader = SequenceSnapshotReader(
            snapshots: [
                Self.emptySnapshot(pid: 123, bundleID: "com.openai.atlas"),
                Self.emptySnapshot(pid: 123, bundleID: "com.openai.atlas"),
                Self.emptySnapshot(pid: 123, bundleID: "com.openai.atlas"),
                Self.emptySnapshot(pid: 123, bundleID: "com.openai.atlas")
            ]
        )
        let engine = SelectionEngine(
            snapshotReader: reader,
            clipboardResolver: StubClipboardResolver(
                result: ClipboardSelectionResult(text: "Hello again", source: .commandCopy)
            ),
            stabilizationDelay: .zero
        )

        let first = await engine.handle(.mouseUp(CGPoint(x: 100, y: 120)))
        let dismiss = await engine.handle(.explicitDismiss)
        let second = await engine.handle(.mouseUp(CGPoint(x: 100, y: 120)))

        guard case let .available(firstSnapshot)? = first else {
            Issue.record("expected first fallback event, got \(String(describing: first))")
            return
        }
        #expect(firstSnapshot.selectedText == "Hello again")
        #expect(dismiss == .invalidated(.explicitDismiss))

        guard case let .available(secondSnapshot)? = second else {
            Issue.record("expected second fallback event after explicit dismiss, got \(String(describing: second))")
            return
        }
        #expect(secondSnapshot.selectedText == "Hello again")
    }

    @Test
    func confirmedSnapshotDoesNotEmitWhenCancelledDuringStabilization() async {
        let reader = SequenceSnapshotReader(
            snapshots: [
                Self.reliableSnapshot(),
                Self.reliableSnapshot()
            ]
        )
        let engine = SelectionEngine(
            snapshotReader: reader,
            clipboardResolver: StubClipboardResolver(result: nil),
            stabilizationDelay: .milliseconds(200)
        )

        let task = Task { await engine.handle(.manualRefresh) }
        task.cancel()
        let event = await task.value

        #expect(event == nil)
    }

    @Test @MainActor
    func browserWithReliableAXTextEmitsDirectlyWithoutClipboardFallback() async {
        let snapshot = Self.reliableSnapshot(
            pid: 9,
            bundleID: "com.openai.atlas",
            anchorSource: .elementFrame,
            anchorConfidence: .low
        )
        let reader = SequenceSnapshotReader(snapshots: [snapshot, snapshot])
        let resolver = TrackingClipboardResolver(
            result: ClipboardSelectionResult(text: "Clipboard", source: .menuCopy)
        )
        let engine = SelectionEngine(
            snapshotReader: reader,
            clipboardResolver: resolver,
            stabilizationDelay: .zero
        )

        let event = await engine.handle(.mouseUp(CGPoint(x: 400, y: 500)))

        guard case let .available(emitted)? = event else {
            Issue.record("expected direct AX available event, got \(String(describing: event))")
            return
        }
        #expect(emitted.selectedText == "Hello")
        #expect(emitted.textSource == .axSelectedText)
        #expect(emitted.anchorSource == .elementFrame)
        #expect(resolver.callCount == 0)
    }

    @Test @MainActor
    func browserWithEmptyAXTextStillUsesClipboardFallback() async {
        let reader = SequenceSnapshotReader(
            snapshots: [
                Self.emptySnapshot(pid: 9, bundleID: "com.openai.atlas"),
                Self.emptySnapshot(pid: 9, bundleID: "com.openai.atlas")
            ]
        )
        let resolver = TrackingClipboardResolver(
            result: ClipboardSelectionResult(text: "Clipboard", source: .menuCopy)
        )
        let engine = SelectionEngine(
            snapshotReader: reader,
            clipboardResolver: resolver,
            stabilizationDelay: .zero
        )

        let event = await engine.handle(.mouseUp(CGPoint(x: 400, y: 500)))

        guard case let .available(emitted)? = event else {
            Issue.record("expected clipboard fallback event, got \(String(describing: event))")
            return
        }
        #expect(emitted.selectedText == "Clipboard")
        #expect(emitted.textSource == .menuCopy)
        #expect(resolver.callCount == 1)
    }

    private static func reliableSnapshot(
        pid: Int32 = 1,
        bundleID: String? = "com.example.app",
        anchorSource: SelectionAnchorSource = .boundsForRange,
        anchorConfidence: SelectionAnchorConfidence = .high
    ) -> SelectionSnapshot {
        SelectionSnapshot(
            sourceAppPID: pid,
            sourceBundleID: bundleID,
            capturedAt: Date(timeIntervalSince1970: 1),
            selectedText: "Hello",
            selectedRange: TextSelectionRange(location: 0, length: 5),
            anchorRect: CGRect(x: 10, y: 20, width: 30, height: 10),
            reliability: .reliable,
            textSource: .axSelectedText,
            anchorSource: anchorSource,
            anchorConfidence: anchorConfidence,
            gestureID: SelectionGestureID(rawValue: UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!)
        )
    }

    private static func emptySnapshot(
        pid: Int32 = 1,
        bundleID: String? = "com.example.app",
        anchorRect: CGRect? = nil,
        anchorSource: SelectionAnchorSource = .unknown,
        anchorConfidence: SelectionAnchorConfidence = .low
    ) -> SelectionSnapshot {
        SelectionSnapshot(
            sourceAppPID: pid,
            sourceBundleID: bundleID,
            capturedAt: Date(timeIntervalSince1970: 2),
            selectedText: "",
            selectedRange: nil,
            anchorRect: anchorRect,
            reliability: .missingText,
            textSource: .unknown,
            anchorSource: anchorSource,
            anchorConfidence: anchorConfidence,
            gestureID: SelectionGestureID(rawValue: UUID(uuidString: "11111111-2222-3333-4444-555555555555")!)
        )
    }
}

@Suite("SelectionEngine clipboard fallback gating")
struct SelectionEngineFallbackGateTests {
    @Test @MainActor
    func clipboardFallbackSkippedForNonTextualContext() async {
        let snapshot = SelectionSnapshot(
            sourceAppPID: 9,
            sourceBundleID: "com.google.Chrome",
            capturedAt: Date(timeIntervalSince1970: 2),
            selectedText: "",
            selectedRange: nil,
            anchorRect: nil,
            reliability: .missingText,
            textSource: .unknown,
            anchorSource: .unknown,
            anchorConfidence: .low,
            isTextualContext: false
        )
        let reader = SequenceSnapshotReader(snapshots: [snapshot, snapshot])
        let resolver = TrackingClipboardResolver(
            result: ClipboardSelectionResult(text: "Clipboard", source: .menuCopy)
        )
        let engine = SelectionEngine(
            snapshotReader: reader,
            clipboardResolver: resolver,
            stabilizationDelay: .zero
        )

        let event = await engine.handle(.mouseUp(CGPoint(x: 100, y: 120)))

        #expect(event == nil)
        #expect(resolver.callCount == 0)
    }
}

private final class SequenceSnapshotReader: SelectionSnapshotReading, @unchecked Sendable {
    private var snapshots: [SelectionSnapshot]
    private let lock = NSLock()

    init(snapshots: [SelectionSnapshot]) {
        self.snapshots = snapshots
    }

    func readCurrentSelection(request: SelectionReadRequest) -> SelectionSnapshot {
        lock.lock()
        defer { lock.unlock() }
        if snapshots.count > 1 {
            return snapshots.removeFirst()
        }
        return snapshots.first ?? SelectionSnapshot(
            sourceAppPID: 0,
            sourceBundleID: nil,
            capturedAt: Date(),
            selectedText: "",
            selectedRange: nil,
            anchorRect: nil,
            reliability: .missingText,
            textSource: .unknown,
            anchorSource: .unknown,
            anchorConfidence: .low
        )
    }
}

private struct StubClipboardResolver: ClipboardSelectionResolving {
    let result: ClipboardSelectionResult?

    func readSelection() async -> ClipboardSelectionResult? {
        result
    }
}

@MainActor
private final class TrackingClipboardResolver: ClipboardSelectionResolving {
    private let result: ClipboardSelectionResult?
    private(set) var callCount = 0

    init(result: ClipboardSelectionResult?) {
        self.result = result
    }

    func readSelection() async -> ClipboardSelectionResult? {
        callCount += 1
        return result
    }
}
