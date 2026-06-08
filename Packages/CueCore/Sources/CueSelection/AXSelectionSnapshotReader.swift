import ApplicationServices
import CueShared
import Foundation
import os

private let readerLog = Logger(subsystem: "com.cue", category: "SelectionReader")

public protocol SelectionSnapshotReading: Sendable {
    func readCurrentSelection(request: SelectionReadRequest) -> SelectionSnapshot
}

public extension SelectionSnapshotReading {
    func readCurrentSelection() -> SelectionSnapshot {
        readCurrentSelection(request: SelectionReadRequest())
    }
}

public struct AXSelectionSnapshotReader: SelectionSnapshotReading, Sendable {
    private let authorization: AXAuthorization
    private let axClient: any AXClientProtocol
    private let textResolver: any SelectionTextResolving
    private let anchorResolver: any SelectionAnchorResolving
    private let capabilityRegistry: AppCapabilityRegistry
    private let reliabilityPolicy: SelectionReliabilityPolicy
    private let now: @Sendable () -> Date

    public init(
        authorization: AXAuthorization = AXAuthorization(),
        axClient: any AXClientProtocol = AXClient(),
        textResolver: any SelectionTextResolving = SelectionTextResolver(),
        anchorResolver: any SelectionAnchorResolving = SelectionAnchorResolver(),
        capabilityRegistry: AppCapabilityRegistry = AppCapabilityRegistry(),
        reliabilityPolicy: SelectionReliabilityPolicy = SelectionReliabilityPolicy(),
        now: @escaping @Sendable () -> Date = Date.init
    ) {
        self.authorization = authorization
        self.axClient = axClient
        self.textResolver = textResolver
        self.anchorResolver = anchorResolver
        self.capabilityRegistry = capabilityRegistry
        self.reliabilityPolicy = reliabilityPolicy
        self.now = now
    }

    public func readCurrentSelection(request: SelectionReadRequest) -> SelectionSnapshot {
        let authorizationState = authorization.status()
        guard authorizationState.isTrusted else {
            readerLog.warning("Accessibility not trusted — returning untrusted snapshot")
            return emptySnapshot(isTrusted: false, gestureID: request.gestureID)
        }

        guard let focusedElement = axClient.focusedElement() else {
            return emptySnapshot(isTrusted: true, gestureID: request.gestureID)
        }

        return focusedSnapshot(for: focusedElement, request: request)
    }

    private func emptySnapshot(
        isTrusted: Bool,
        gestureID: SelectionGestureID
    ) -> SelectionSnapshot {
        makeSnapshot(
            from: SelectionSnapshotComponents(
                selectedText: nil,
                selectedRange: nil,
                anchorRect: nil,
                isTrusted: isTrusted
            ),
            sourceAppPID: 0,
            sourceBundleID: nil,
            textSource: .unknown,
            anchorSource: .unknown,
            anchorConfidence: .low,
            gestureID: gestureID
        )
    }

    private func focusedSnapshot(
        for focusedElement: AXUIElement,
        request: SelectionReadRequest
    ) -> SelectionSnapshot {
        let processIdentifier = axClient.processIdentifier(for: focusedElement)
        let bundleID = axClient.bundleIdentifier(for: processIdentifier)
        let capabilities = capabilityRegistry.capabilities(for: bundleID)
        let textResolution = textResolver.resolve(
            element: focusedElement,
            bundleID: bundleID,
            capabilities: capabilities,
            client: axClient
        )
        let anchorResolution = anchorResolver.resolve(
            element: focusedElement,
            textResolution: textResolution,
            preferredMouseAXPoint: request.preferredMouseAXPoint,
            capabilities: capabilities,
            client: axClient
        )

        let components = SelectionSnapshotComponents(
            selectedText: textResolution.text,
            selectedRange: textResolution.primaryRange,
            anchorRect: anchorResolution.rect,
            isTrusted: true
        )

        let role = axClient.stringAttribute(kAXRoleAttribute as CFString, on: focusedElement)
        let isTextualContext = AXRoleClassifier.isTextualContext(forRole: role)

        let bundleLogValue = bundleID ?? "nil"
        readerLog.debug(
            """
            Selection read — pid: \(processIdentifier), bundle: \(bundleLogValue), \
            textSource: \(textResolution.source.rawValue), \
            anchorSource: \(anchorResolution.source.rawValue)
            """
        )

        return makeSnapshot(
            from: components,
            sourceAppPID: processIdentifier,
            sourceBundleID: bundleID,
            textSource: textResolution.source,
            anchorSource: anchorResolution.source,
            anchorConfidence: anchorResolution.confidence,
            isTextualContext: isTextualContext,
            gestureID: request.gestureID
        )
    }

    public func makeSnapshot(
        from components: SelectionSnapshotComponents,
        sourceAppPID: Int32,
        sourceBundleID: String?,
        textSource: SelectionTextSource = .unknown,
        anchorSource: SelectionAnchorSource = .unknown,
        anchorConfidence: SelectionAnchorConfidence = .high,
        isTextualContext: Bool = true,
        gestureID: SelectionGestureID = SelectionGestureID()
    ) -> SelectionSnapshot {
        let reliability = reliabilityPolicy.reliability(for: components)
        return SelectionSnapshot(
            sourceAppPID: sourceAppPID,
            sourceBundleID: sourceBundleID,
            capturedAt: now(),
            selectedText: components.selectedText ?? "",
            selectedRange: components.selectedRange,
            anchorRect: components.anchorRect,
            reliability: reliability,
            textSource: textSource,
            anchorSource: anchorSource,
            anchorConfidence: anchorConfidence,
            isTextualContext: isTextualContext,
            gestureID: gestureID
        )
    }
}
