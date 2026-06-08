import AppKit
import Combine
import CueOverlaySupport
import CueProviderOpenAI
import CueSelection
import CueShared
import CueTranslationDomain
import Foundation
import os
import SwiftUI

let coordinatorLog = Logger(subsystem: "com.cue", category: "AppCoordinator")

@MainActor
public final class AppCoordinator: ObservableObject {
    @Published public private(set) var accessibilityState: AccessibilityAuthorizationState
    public var isAccessibilityTrusted: Bool {
        accessibilityState.isTrusted
    }

    public let settingsStore: ProviderSettingsStore
    public let menuHost: OverlayPanelHost<TranslateMenuView>
    public let resultHost: OverlayPanelHost<TranslationResultView>

    private let authorization: AXAuthorization
    private let selectionObserver: any SelectionMonitoring
    let sessionController: SessionController
    let placementPolicy: OverlayPlacementPolicy
    let screenSelectionPolicy: OverlayScreenSelectionPolicy
    let screenProvider: @MainActor () -> [OverlayScreenCandidate]
    let primaryScreenTopProvider: @MainActor () -> CGFloat
    private let workspaceNotificationCenter: NotificationCenter
    private var selectionTask: Task<Void, Never>?
    var loadingDelayTask: Task<Void, Never>?
    private var localEventMonitor: Any?
    private var globalMouseMonitor: Any?
    private var globalKeyMonitor: Any?
    private var workspaceTokens: [NSObjectProtocol] = []

    public init(
        settingsStore: ProviderSettingsStore,
        authorization: AXAuthorization = AXAuthorization(),
        selectionObserver: any SelectionMonitoring = AXSelectionObserver(),
        provider: any TranslationProviding = OpenAITranslationProvider(),
        placementPolicy: OverlayPlacementPolicy = OverlayPlacementPolicy(),
        screenSelectionPolicy: OverlayScreenSelectionPolicy? = nil,
        menuHost: OverlayPanelHost<TranslateMenuView> = OverlayPanelHost(),
        resultHost: OverlayPanelHost<TranslationResultView> = OverlayPanelHost(),
        screenProvider: @escaping @MainActor () -> [OverlayScreenCandidate] = {
            NSScreen.screens.map {
                OverlayScreenCandidate(screenFrame: $0.frame, visibleFrame: $0.visibleFrame)
            }
        },
        primaryScreenTopProvider: @escaping @MainActor () -> CGFloat = {
            NSScreen.screens.first?.frame.maxY ?? 0
        },
        workspaceNotificationCenter: NotificationCenter = NSWorkspace.shared.notificationCenter
    ) {
        self.settingsStore = settingsStore
        self.authorization = authorization
        self.selectionObserver = selectionObserver
        sessionController = SessionController(provider: provider)
        self.placementPolicy = placementPolicy
        self.screenSelectionPolicy = screenSelectionPolicy ?? OverlayScreenSelectionPolicy()
        self.menuHost = menuHost
        self.resultHost = resultHost
        self.screenProvider = screenProvider
        self.primaryScreenTopProvider = primaryScreenTopProvider
        self.workspaceNotificationCenter = workspaceNotificationCenter
        accessibilityState = authorization.status()
        sessionController.onStateChange = { [weak self] state in
            self?.render(state)
        }
    }

    isolated deinit {
        stop()
    }

    public func start() {
        refreshAccessibilityPermission()
        let isAccessibilityTrusted = accessibilityState.isTrusted
        coordinatorLog.info(
            "AppCoordinator starting — accessibility trusted: \(isAccessibilityTrusted)"
        )
        observeWorkspace()
        let stream = selectionObserver.events()
        selectionTask = Task { @MainActor [weak self] in
            for await event in stream {
                guard let self else { return }
                self.consume(selectionEvent: event)
            }
        }
    }

    public func stop() {
        selectionTask?.cancel()
        selectionTask = nil
        selectionObserver.stop()
        workspaceTokens.forEach(workspaceNotificationCenter.removeObserver)
        workspaceTokens.removeAll()
        removeEventMonitors()
        menuHost.hide()
        resultHost.hide()
    }

    public func refreshAccessibilityPermission() {
        accessibilityState = authorization.status()
    }

    public func promptForAccessibilityPermission() {
        accessibilityState = authorization.status(prompt: true)
    }

    public func requestTranslation(preset: PromptPreset) {
        sessionController.requestTranslation(with: settingsStore.draft, prompt: preset.template)
    }

    public func apply(platformSignal: PlatformSignal) {
        switch platformSignal.kind {
        case .outsideClick, .escapePressed, .sourceAppDeactivated, .sourceWindowLostFocus, .selectionInvalidated:
            selectionObserver.invalidateCurrentSelection()
        case .invalidSettings:
            break
        }
        sessionController.handle(platformSignal: platformSignal)
    }

    public func apply(selectionEvent: SelectionEvent) {
        sessionController.handle(selectionEvent: selectionEvent)
    }

    private func observeWorkspace() {
        guard workspaceTokens.isEmpty else {
            return
        }

        let deactivated = workspaceNotificationCenter.addObserver(
            forName: NSWorkspace.didDeactivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let processIdentifier = (
                notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            )?.processIdentifier
            Task { @MainActor [weak self] in
                guard
                    let self,
                    let processIdentifier,
                    processIdentifier == currentSourcePID
                else {
                    return
                }

                apply(platformSignal: PlatformSignal(kind: .sourceAppDeactivated))
            }
        }

        workspaceTokens = [deactivated]
    }

    private var currentSourcePID: pid_t? {
        sessionController.state.presentation?.selection.sourceAppPID
    }

    func updateEventMonitors(for state: SessionState) {
        if state == .hidden {
            removeEventMonitors()
            return
        }

        installLocalEventMonitor()
        installGlobalMouseMonitor()
        installGlobalKeyMonitor()
    }

    private func installLocalEventMonitor() {
        if localEventMonitor == nil {
            let mask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .keyDown]
            localEventMonitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
                Task { @MainActor in
                    self?.handle(event: event)
                }
                return event
            }
        }
    }

    private func installGlobalMouseMonitor() {
        if globalMouseMonitor == nil {
            let mask: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown]
            globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: mask) { [weak self] _ in
                Task { @MainActor in
                    self?.handleOutsideClick(point: NSEvent.mouseLocation)
                }
            }
        }
    }

    private func installGlobalKeyMonitor() {
        if globalKeyMonitor == nil {
            globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
                Task { @MainActor in
                    self?.handle(event: event)
                }
            }
        }
    }

    private func removeEventMonitors() {
        if let localEventMonitor {
            NSEvent.removeMonitor(localEventMonitor)
            self.localEventMonitor = nil
        }

        if let globalMouseMonitor {
            NSEvent.removeMonitor(globalMouseMonitor)
            self.globalMouseMonitor = nil
        }

        if let globalKeyMonitor {
            NSEvent.removeMonitor(globalKeyMonitor)
            self.globalKeyMonitor = nil
        }
    }

    private func handle(event: NSEvent) {
        if event.type == .keyDown, event.keyCode == 53 {
            apply(platformSignal: PlatformSignal(kind: .escapePressed))
            return
        }

        if event.type == .leftMouseDown || event.type == .rightMouseDown {
            handleOutsideClick(point: screenPoint(for: event))
        }
    }

    private func screenPoint(for event: NSEvent) -> CGPoint {
        guard let window = event.window else {
            return NSEvent.mouseLocation
        }

        return window.convertPoint(toScreen: event.locationInWindow)
    }

    private func handleOutsideClick(point: CGPoint) {
        guard sessionController.state != .hidden else {
            return
        }

        if menuHost.contains(point: point) || resultHost.contains(point: point) {
            return
        }

        apply(platformSignal: PlatformSignal(kind: .outsideClick))
    }
}
