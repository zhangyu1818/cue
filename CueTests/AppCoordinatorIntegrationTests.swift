import AppKit
import CoreGraphics
@testable import CueAppSupport
import CueOverlaySupport
import CueSelection
import CueShared
import CueTranslationDomain
import Foundation
import Testing

@MainActor
struct AppCoordinatorIntegrationTests {
    @Test
    func usesNonActivatingPanels() {
        let menuHost = OverlayPanelHost<TranslateMenuView>()
        let resultHost = OverlayPanelHost<TranslationResultView>()

        #expect(menuHost.panel.styleMask.contains(.nonactivatingPanel))
        #expect(resultHost.panel.styleMask.contains(.nonactivatingPanel))
        #expect(menuHost.panel.styleMask.contains(.borderless))
        #expect(resultHost.panel.styleMask.contains(.borderless))
    }

    @Test
    func hidesOverlaysOnOutsideClickSignal() {
        let monitor = RecordingSelectionMonitor()
        let coordinator = makeCoordinator(selectionMonitor: monitor)
        let snapshot = SelectionSnapshot(
            sourceAppPID: 42,
            sourceBundleID: "com.example.app",
            capturedAt: Date(),
            selectedText: "Hello",
            selectedRange: TextSelectionRange(location: 0, length: 5),
            anchorRect: .init(x: 30, y: 30, width: 20, height: 20),
            reliability: .reliable
        )

        coordinator.apply(selectionEvent: .available(snapshot))
        #expect(coordinator.menuHost.isPresented)

        coordinator.apply(platformSignal: PlatformSignal(kind: .outsideClick))

        #expect(!coordinator.menuHost.isPresented)
        #expect(!coordinator.resultHost.isPresented)
        #expect(monitor.invalidateCallCount == 1)
    }

    @Test
    func hidesOverlaysOnEscapeSignal() {
        let coordinator = makeCoordinator()
        let snapshot = SelectionSnapshot(
            sourceAppPID: 42,
            sourceBundleID: "com.example.app",
            capturedAt: Date(),
            selectedText: "Hello",
            selectedRange: TextSelectionRange(location: 0, length: 5),
            anchorRect: .init(x: 30, y: 30, width: 20, height: 20),
            reliability: .reliable
        )

        coordinator.apply(selectionEvent: .available(snapshot))
        #expect(coordinator.menuHost.isPresented)

        coordinator.apply(platformSignal: PlatformSignal(kind: .escapePressed))

        #expect(!coordinator.menuHost.isPresented)
        #expect(!coordinator.resultHost.isPresented)
    }

    @Test
    func hidesOverlaysOnSourceAppDeactivationSignal() {
        let coordinator = makeCoordinator()
        let snapshot = SelectionSnapshot(
            sourceAppPID: 42,
            sourceBundleID: "com.example.app",
            capturedAt: Date(),
            selectedText: "Hello",
            selectedRange: TextSelectionRange(location: 0, length: 5),
            anchorRect: .init(x: 30, y: 30, width: 20, height: 20),
            reliability: .reliable
        )

        coordinator.apply(selectionEvent: .available(snapshot))
        #expect(coordinator.menuHost.isPresented)

        coordinator.apply(platformSignal: PlatformSignal(kind: .sourceAppDeactivated))

        #expect(!coordinator.menuHost.isPresented)
        #expect(!coordinator.resultHost.isPresented)
    }

    @Test(.timeLimit(.minutes(1)))
    func startConsumesSelectionStream() async throws {
        let snapshot = SelectionSnapshot(
            sourceAppPID: 77,
            sourceBundleID: "com.example.app",
            capturedAt: Date(),
            selectedText: "Hello",
            selectedRange: TextSelectionRange(location: 0, length: 5),
            anchorRect: .init(x: 30, y: 30, width: 20, height: 20),
            reliability: .reliable,
            textSource: .axSelectedText,
            anchorSource: .boundsForRange,
            anchorConfidence: .high
        )
        let monitor = StubSelectionMonitor(events: [.available(snapshot)])
        let coordinator = makeCoordinator(selectionMonitor: monitor)

        coordinator.start()
        try await Task.sleep(for: .milliseconds(50))

        #expect(coordinator.menuHost.isPresented)
        coordinator.stop()
    }
}

@MainActor
private func makeCoordinator(
    selectionMonitor: any SelectionMonitoring = AXSelectionObserver(snapshotReader: StubSnapshotReader())
) -> AppCoordinator {
    let store = ProviderSettingsStore(
        userDefaults: UserDefaults(suiteName: UUID().uuidString)!,
        keychain: InMemoryKeychainStore()
    )
    store.baseURL = "https://example.com/v1/chat/completions"
    store.apiKey = "secret"
    store.model = "gpt-test"
    store.timeoutSeconds = 30
    return AppCoordinator(
        settingsStore: store,
        authorization: AXAuthorization(),
        selectionObserver: selectionMonitor,
        provider: StubTranslationProvider(),
        placementPolicy: OverlayPlacementPolicy(
            menuSize: .init(width: 156, height: 38),
            resultSize: .init(width: 320, height: 180),
            spacing: 12
        ),
        menuHost: OverlayPanelHost<TranslateMenuView>(),
        resultHost: OverlayPanelHost<TranslationResultView>()
    )
}

private struct StubTranslationProvider: TranslationProviding {
    func translate(_ request: TranslationRequest) async throws -> TranslationOutcome {
        TranslationOutcome(sessionID: request.sessionID, requestID: request.requestID, translatedText: "Bonjour")
    }
}

@MainActor
private final class StubSelectionMonitor: SelectionMonitoring {
    private let seededEvents: [SelectionEvent]

    init(events: [SelectionEvent]) {
        seededEvents = events
    }

    func events() -> AsyncStream<SelectionEvent> {
        AsyncStream { continuation in
            for event in seededEvents {
                continuation.yield(event)
            }
            continuation.finish()
        }
    }

    func invalidateCurrentSelection() {}

    func stop() {}
}

@MainActor
private final class RecordingSelectionMonitor: SelectionMonitoring {
    private(set) var invalidateCallCount = 0

    func events() -> AsyncStream<SelectionEvent> {
        AsyncStream { continuation in
            continuation.finish()
        }
    }

    func invalidateCurrentSelection() {
        invalidateCallCount += 1
    }

    func stop() {}
}

private struct StubSnapshotReader: SelectionSnapshotReading {
    func readCurrentSelection(request: SelectionReadRequest) -> SelectionSnapshot {
        SelectionSnapshot(
            sourceAppPID: 0,
            sourceBundleID: nil,
            capturedAt: Date(),
            selectedText: "",
            selectedRange: nil,
            anchorRect: nil,
            reliability: .unsupported
        )
    }
}
