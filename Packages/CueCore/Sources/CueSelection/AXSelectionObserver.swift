import AppKit
import ApplicationServices
import CueShared
import Foundation
import os

private let observerLog = Logger(subsystem: "com.cue", category: "SelectionObserver")

@MainActor
public final class AXSelectionObserver: SelectionMonitoring {
    public typealias Handler = @MainActor @Sendable (SelectionSnapshot) -> Void

    private let snapshotReader: any SelectionSnapshotReading
    private let workspaceNotificationCenter: NotificationCenter
    private let bundleBehaviorRegistry: BundleBehaviorRegistry
    private let engine: SelectionEngine
    private let enableSystemEventSources: Bool
    private var handler: Handler?
    private var eventContinuation: AsyncStream<SelectionEvent>.Continuation?
    private var eventStream: AsyncStream<SelectionEvent>?
    private var isMonitoring = false
    private var workspaceTokens: [NSObjectProtocol] = []
    private var observer: AXObserver?
    private var observedAppElement: AXUIElement?
    private var observedPID: pid_t?
    private var mouseEventMonitor: Any?
    private var mouseDownLocation: CGPoint?
    private var pendingMouseUpTask: Task<Void, Never>?
    private var pendingTriggerTask: Task<Void, Never>?

    private let defaultMouseUpPollingDelay: Duration

    public init(
        snapshotReader: any SelectionSnapshotReading = AXSelectionSnapshotReader(),
        clipboardFallback: any ClipboardSelectionResolving = ClipboardFallbackReader(),
        bundleBehaviorRegistry: BundleBehaviorRegistry = BundleBehaviorRegistry(),
        capabilityRegistry: AppCapabilityRegistry = AppCapabilityRegistry(),
        workspaceNotificationCenter: NotificationCenter = NSWorkspace.shared.notificationCenter,
        mouseUpPollingDelay: Duration = .milliseconds(35),
        stabilizationDelay: Duration = .milliseconds(35),
        enableSystemEventSources: Bool = true
    ) {
        self.snapshotReader = snapshotReader
        self.workspaceNotificationCenter = workspaceNotificationCenter
        self.bundleBehaviorRegistry = bundleBehaviorRegistry
        defaultMouseUpPollingDelay = mouseUpPollingDelay
        self.enableSystemEventSources = enableSystemEventSources
        engine = SelectionEngine(
            snapshotReader: snapshotReader,
            bundleBehaviorRegistry: bundleBehaviorRegistry,
            clipboardResolver: clipboardFallback,
            capabilityRegistry: capabilityRegistry,
            stabilizationDelay: stabilizationDelay
        )
    }

    isolated deinit {
        teardown()
    }

    public func start(handler: @escaping Handler) {
        observerLog.info("SelectionObserver starting")
        self.handler = handler
        startMonitoringIfNeeded()
    }

    public func stop() {
        teardown()
        Task {
            await engine.reset()
        }
    }

    private func teardown() {
        workspaceTokens.forEach(workspaceNotificationCenter.removeObserver)
        workspaceTokens.removeAll()
        removeMouseEventMonitor()
        detachObserver()
        pendingTriggerTask?.cancel()
        pendingTriggerTask = nil
        handler = nil
        eventContinuation?.finish()
        eventContinuation = nil
        eventStream = nil
        isMonitoring = false
    }

    public func events() -> AsyncStream<SelectionEvent> {
        if let eventStream {
            return eventStream
        }

        let (stream, continuation) = AsyncStream.makeStream(
            of: SelectionEvent.self,
            bufferingPolicy: .bufferingNewest(8)
        )

        continuation.onTermination = { [weak self] _ in
            Task { @MainActor in
                self?.stop()
            }
        }
        eventContinuation = continuation
        eventStream = stream
        startMonitoringIfNeeded()
        return stream
    }

    public func refresh() {
        schedule(trigger: .manualRefresh)
    }

    public func invalidateCurrentSelection() {
        pendingMouseUpTask?.cancel()
        pendingMouseUpTask = nil
        pendingTriggerTask?.cancel()
        pendingTriggerTask = nil
        Task {
            await engine.clearCurrentSelection()
        }
    }

    func refreshWithFallback(mouseAXPoint: CGPoint) {
        schedule(trigger: .mouseUp(mouseAXPoint))
    }

    private func startMonitoringIfNeeded() {
        guard !isMonitoring else {
            return
        }

        if enableSystemEventSources {
            observeWorkspace()
            installMouseEventMonitor()
            attachToFrontmostApplication()
        }
        isMonitoring = true
        refresh()
    }

    private func observeWorkspace() {
        guard workspaceTokens.isEmpty else {
            return
        }

        let activated = workspaceNotificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.attachToFrontmostApplication()
                self.schedule(trigger: .frontmostAppChanged)
                self.schedule(trigger: .manualRefresh)
            }
        }

        let deactivated = workspaceNotificationCenter.addObserver(
            forName: NSWorkspace.didDeactivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.schedule(trigger: .windowLostFocus)
            }
        }

        workspaceTokens = [activated, deactivated]
    }

    private func attachToFrontmostApplication() {
        guard let app = NSWorkspace.shared.frontmostApplication else {
            detachObserver()
            return
        }

        if observedPID == app.processIdentifier {
            return
        }

        detachObserver()
        attachObserver(to: app.processIdentifier)
    }

    private func attachObserver(to pid: pid_t) {
        var observer: AXObserver?
        let result = AXObserverCreate(pid, Self.callback, &observer)
        guard result == .success, let observer else {
            observerLog.error("AXObserverCreate failed for pid \(pid) — AXError: \(result.rawValue)")
            return
        }

        let applicationElement = AXUIElementCreateApplication(pid)
        let notifications: [String] = [
            kAXFocusedUIElementChangedNotification,
            kAXFocusedWindowChangedNotification,
            kAXSelectedTextChangedNotification
        ]

        for notification in notifications {
            let addResult = AXObserverAddNotification(
                observer,
                applicationElement,
                notification as CFString,
                Unmanaged.passUnretained(self).toOpaque()
            )
            if addResult != .success {
                observerLog.warning(
                    "AXObserverAddNotification failed for \(notification) pid \(pid) — AXError: \(addResult.rawValue)"
                )
            }
        }

        let source = AXObserverGetRunLoopSource(observer)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)

        self.observer = observer
        observedAppElement = applicationElement
        observedPID = pid
    }

    private func detachObserver() {
        guard let observer, let observedAppElement else {
            observer = nil
            observedAppElement = nil
            observedPID = nil
            return
        }

        let notifications: [String] = [
            kAXFocusedUIElementChangedNotification,
            kAXFocusedWindowChangedNotification,
            kAXSelectedTextChangedNotification
        ]

        for notification in notifications {
            AXObserverRemoveNotification(observer, observedAppElement, notification as CFString)
        }

        let source = AXObserverGetRunLoopSource(observer)
        CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)

        self.observer = nil
        self.observedAppElement = nil
        observedPID = nil
    }

    private func installMouseEventMonitor() {
        guard mouseEventMonitor == nil else {
            return
        }

        mouseEventMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseUp]
        ) { [weak self] event in
            let isDown = event.type == .leftMouseDown
            let downLocation = isDown ? NSEvent.mouseLocation : nil
            Task { @MainActor in
                guard let self else { return }
                if isDown {
                    self.mouseDownLocation = downLocation
                } else {
                    self.scheduleMouseUpRefresh()
                }
            }
        }
    }

    private func removeMouseEventMonitor() {
        pendingMouseUpTask?.cancel()
        pendingMouseUpTask = nil
        mouseDownLocation = nil
        if let mouseEventMonitor {
            NSEvent.removeMonitor(mouseEventMonitor)
            self.mouseEventMonitor = nil
        }
    }

    private func scheduleMouseUpRefresh() {
        pendingMouseUpTask?.cancel()

        let mouseAppKit = NSEvent.mouseLocation

        guard
            let downLocation = mouseDownLocation,
            Self.isDragSelection(from: downLocation, to: mouseAppKit)
        else {
            mouseDownLocation = nil
            return
        }
        mouseDownLocation = nil

        let bundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        let delay = bundleBehaviorRegistry.behavior(for: bundleID).mouseUpDelay
        let effectiveDelay = delay == .zero ? defaultMouseUpPollingDelay : delay

        let converter = AXCoordinateConverter(primaryScreenTop: NSScreen.screens.first?.frame.maxY ?? 0)
        let mouseAXPoint = converter.toAX(appKitPoint: mouseAppKit)

        pendingMouseUpTask = Task { @MainActor [weak self] in
            do {
                try await Task.sleep(for: effectiveDelay)
            } catch {
                return
            }
            self?.refreshWithFallback(mouseAXPoint: mouseAXPoint)
        }
    }

    nonisolated static let dragSelectionThreshold: CGFloat = 4

    nonisolated static func isDragSelection(
        from start: CGPoint,
        to end: CGPoint,
        threshold: CGFloat = dragSelectionThreshold
    ) -> Bool {
        let deltaX = end.x - start.x
        let deltaY = end.y - start.y
        return (deltaX * deltaX + deltaY * deltaY) >= threshold * threshold
    }

    private func schedule(trigger: SelectionTrigger) {
        pendingTriggerTask?.cancel()
        pendingTriggerTask = Task { @MainActor [weak self] in
            guard let self else {
                return
            }
            let event = await engine.handle(trigger)
            guard !Task.isCancelled, let event else {
                return
            }
            emit(event)
        }
    }

    private func emit(_ event: SelectionEvent) {
        switch event {
        case let .available(snapshot), let .unavailable(snapshot):
            handler?(snapshot)
        case .invalidated:
            break
        }
        eventContinuation?.yield(event)
    }

    private static let callback: AXObserverCallback = { _, _, notification, refcon in
        guard let refcon else {
            return
        }

        let observer = Unmanaged<AXSelectionObserver>.fromOpaque(refcon).takeUnretainedValue()
        let name = notification as String
        Task { @MainActor in
            observer.schedule(trigger: .axNotification(name))
        }
    }
}
