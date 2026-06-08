import CueShared
import Foundation

enum SelectionTrigger {
    case manualRefresh
    case axNotification(String)
    case mouseUp(CGPoint)
    case frontmostAppChanged
    case windowLostFocus
    case explicitDismiss
}

private struct FallbackSnapshotInput {
    let text: String
    let textSource: SelectionTextSource
    let anchorRect: CGRect?
    let anchorSource: SelectionAnchorSource
    let anchorConfidence: SelectionAnchorConfidence
    let gestureID: SelectionGestureID
}

private struct FallbackAnchor {
    let rect: CGRect?
    let source: SelectionAnchorSource
    let confidence: SelectionAnchorConfidence
}

actor SelectionEngine {
    private let snapshotReader: any SelectionSnapshotReading
    private let bundleBehaviorRegistry: BundleBehaviorRegistry
    private let clipboardResolver: any ClipboardSelectionResolving
    private let capabilityRegistry: AppCapabilityRegistry
    private let reliabilityPolicy: SelectionReliabilityPolicy
    private let stabilizer: SelectionStabilizer
    private let stabilizationDelay: Duration
    private let now: @Sendable () -> Date

    private var lastDelivered: SelectionFingerprint?
    private var guardedFallbackPID: pid_t?

    init(
        snapshotReader: any SelectionSnapshotReading,
        bundleBehaviorRegistry: BundleBehaviorRegistry = BundleBehaviorRegistry(),
        clipboardResolver: any ClipboardSelectionResolving,
        capabilityRegistry: AppCapabilityRegistry = AppCapabilityRegistry(),
        reliabilityPolicy: SelectionReliabilityPolicy = SelectionReliabilityPolicy(),
        stabilizer: SelectionStabilizer = SelectionStabilizer(),
        stabilizationDelay: Duration = .milliseconds(35),
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.snapshotReader = snapshotReader
        self.bundleBehaviorRegistry = bundleBehaviorRegistry
        self.clipboardResolver = clipboardResolver
        self.capabilityRegistry = capabilityRegistry
        self.reliabilityPolicy = reliabilityPolicy
        self.stabilizer = stabilizer
        self.stabilizationDelay = stabilizationDelay
        self.now = now
    }

    func handle(_ trigger: SelectionTrigger) async -> SelectionEvent? {
        switch trigger {
        case .frontmostAppChanged:
            invalidate(.frontmostAppChanged)
        case .windowLostFocus:
            invalidate(.windowLostFocus)
        case .explicitDismiss:
            invalidate(.explicitDismiss)
        case let .mouseUp(point):
            await processSelection(
                request: SelectionReadRequest(preferredMouseAXPoint: point),
                allowsFallbacks: true
            )
        case .manualRefresh, .axNotification:
            await processSelection(
                request: SelectionReadRequest(),
                allowsFallbacks: false
            )
        }
    }

    func reset() {
        lastDelivered = nil
        guardedFallbackPID = nil
    }

    func clearCurrentSelection() {
        lastDelivered = nil
        guardedFallbackPID = nil
    }

    private func processSelection(
        request: SelectionReadRequest,
        allowsFallbacks: Bool
    ) async -> SelectionEvent? {
        let first = snapshotReader.readCurrentSelection(request: request)
        if shouldSuppress(snapshot: first) {
            return nil
        }

        guard let second = await confirmedSnapshot(after: first, request: request) else {
            return nil
        }
        if shouldSuppress(snapshot: second) {
            return nil
        }

        let bundleBehavior = bundleBehaviorRegistry.behavior(
            for: second.sourceBundleID ?? first.sourceBundleID
        )

        if let directEvent = directEvent(
            from: first,
            confirmedBy: second,
            allowsFallbacks: allowsFallbacks,
            bundleBehavior: bundleBehavior,
            request: request
        ) {
            track(directEvent)
            return directEvent
        }

        guard allowsFallbacks else {
            return nil
        }

        if let clipboardEvent = await clipboardFallbackEvent(
            from: second,
            request: request,
            bundleBehavior: bundleBehavior
        ) {
            track(clipboardEvent)
            return clipboardEvent
        }

        return nil
    }

    private func clipboardFallbackEvent(
        from snapshot: SelectionSnapshot,
        request: SelectionReadRequest,
        bundleBehavior: BundleBehavior
    ) async -> SelectionEvent? {
        let capabilities = capabilityRegistry.capabilities(for: snapshot.sourceBundleID)

        guard capabilities.allowsClipboardFallback,
              snapshot.isTextualContext,
              let fallback = await clipboardResolver.readSelection()
        else {
            return nil
        }

        guard !Task.isCancelled else {
            return nil
        }

        guard currentSnapshotMatches(snapshot, request: request) else {
            return nil
        }

        let anchor = fallbackAnchor(
            from: snapshot,
            request: request,
            bundleBehavior: bundleBehavior
        )
        let input = FallbackSnapshotInput(
            text: fallback.text,
            textSource: fallback.source,
            anchorRect: anchor.rect,
            anchorSource: anchor.source,
            anchorConfidence: anchor.confidence,
            gestureID: request.gestureID
        )

        let enhanced = makeFallbackSnapshot(
            from: snapshot,
            input: input
        )

        guard enhanced.isReliable else {
            return .unavailable(enhanced)
        }

        guardedFallbackPID = snapshot.sourceAppPID
        return .available(enhanced)
    }

    private func confirmedSnapshot(
        after _: SelectionSnapshot,
        request: SelectionReadRequest
    ) async -> SelectionSnapshot? {
        if stabilizationDelay == .zero {
            return snapshotReader.readCurrentSelection(request: request)
        }

        do {
            try await Task.sleep(for: stabilizationDelay)
        } catch {
            return nil
        }
        guard !Task.isCancelled else {
            return nil
        }
        return snapshotReader.readCurrentSelection(request: request)
    }

    private func directEvent(
        from first: SelectionSnapshot,
        confirmedBy second: SelectionSnapshot,
        allowsFallbacks: Bool,
        bundleBehavior: BundleBehavior,
        request: SelectionReadRequest
    ) -> SelectionEvent? {
        guard let event = stabilizer.event(
            from: first,
            confirmedBy: second,
            lastDelivered: lastDelivered
        ) else {
            return nil
        }

        switch event {
        case let .unavailable(snapshot)
            where allowsFallbacks &&
            snapshot.selectedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty:
            return nil
        case let .available(snapshot)
            where allowsFallbacks &&
            bundleBehavior.prefersAggressiveClipboardFallback &&
            snapshot.selectedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty:
            return nil
        default:
            return event
        }
    }

    private func shouldPreferMouseAnchor(
        for snapshot: SelectionSnapshot,
        bundleBehavior: BundleBehavior,
        request: SelectionReadRequest
    ) -> Bool {
        guard request.preferredMouseAXPoint != nil else {
            return false
        }

        if snapshot.anchorRect == nil {
            return true
        }

        if snapshot.anchorSource == .elementFrame {
            return true
        }

        return bundleBehavior.prefersAggressiveClipboardFallback && snapshot.anchorConfidence == .low
    }
}

private extension SelectionEngine {
    func currentSnapshotMatches(
        _ snapshot: SelectionSnapshot,
        request: SelectionReadRequest
    ) -> Bool {
        snapshotReader.readCurrentSelection(request: request).sourceAppPID == snapshot.sourceAppPID
    }

    func fallbackAnchor(
        from snapshot: SelectionSnapshot,
        request: SelectionReadRequest,
        bundleBehavior: BundleBehavior
    ) -> FallbackAnchor {
        let useMouseAnchor = shouldPreferMouseAnchor(
            for: snapshot,
            bundleBehavior: bundleBehavior,
            request: request
        )

        if useMouseAnchor {
            return FallbackAnchor(
                rect: request.preferredMouseAXPoint.map(mouseRect(for:)),
                source: .mousePoint,
                confidence: .low
            )
        }

        if let anchorRect = snapshot.anchorRect {
            return FallbackAnchor(
                rect: anchorRect,
                source: snapshot.anchorSource,
                confidence: snapshot.anchorConfidence
            )
        }

        return FallbackAnchor(
            rect: request.preferredMouseAXPoint.map(mouseRect(for:)),
            source: .mousePoint,
            confidence: .low
        )
    }

    func makeFallbackSnapshot(
        from snapshot: SelectionSnapshot,
        input: FallbackSnapshotInput
    ) -> SelectionSnapshot {
        let components = SelectionSnapshotComponents(
            selectedText: input.text,
            selectedRange: snapshot.selectedRange,
            anchorRect: input.anchorRect,
            isTrusted: snapshot.reliability != .untrusted
        )

        return SelectionSnapshot(
            sourceAppPID: snapshot.sourceAppPID,
            sourceBundleID: snapshot.sourceBundleID,
            capturedAt: now(),
            selectedText: input.text,
            selectedRange: snapshot.selectedRange,
            anchorRect: input.anchorRect,
            reliability: reliabilityPolicy.reliability(for: components),
            textSource: input.textSource,
            anchorSource: input.anchorSource,
            anchorConfidence: input.anchorConfidence,
            gestureID: input.gestureID
        )
    }

    func shouldSuppress(snapshot: SelectionSnapshot) -> Bool {
        guard let activeGuardedPID = guardedFallbackPID else {
            return false
        }

        let text = snapshot.selectedText.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty, snapshot.sourceAppPID == activeGuardedPID {
            return true
        }

        if !text.isEmpty {
            guardedFallbackPID = nil
        }

        return false
    }

    func invalidate(_ reason: SelectionInvalidationReason) -> SelectionEvent? {
        guard lastDelivered != nil else {
            guardedFallbackPID = nil
            return nil
        }

        lastDelivered = nil
        guardedFallbackPID = nil
        return .invalidated(reason)
    }

    func track(_ event: SelectionEvent) {
        switch event {
        case let .available(snapshot):
            lastDelivered = SelectionFingerprint(snapshot: snapshot)
        case .unavailable:
            break
        case .invalidated:
            lastDelivered = nil
        }
    }

    func mouseRect(for point: CGPoint) -> CGRect {
        CGRect(x: point.x - 1, y: point.y - 10, width: 2, height: 12)
    }
}
