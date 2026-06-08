import AppKit
import CueAppSupport
import SwiftUI

@MainActor
final class CueApplicationDelegate: NSObject, NSApplicationDelegate {
    let settingsStore = ProviderSettingsStore()
    let runtimeMode = AppRuntimeMode(environment: ProcessInfo.processInfo.environment)
    lazy var coordinator = AppCoordinator(settingsStore: settingsStore)
    private var uiTestWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if runtimeMode.isUITesting {
            NSApplication.shared.setActivationPolicy(.regular)
        }

        if runtimeMode.isExplicitUITesting {
            showUITestWindow()
            return
        }

        guard runtimeMode.shouldStartSelectionMonitoring else {
            return
        }

        NSApplication.shared.setActivationPolicy(.accessory)
        coordinator.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        if runtimeMode.isExplicitUITesting {
            uiTestWindow?.close()
            uiTestWindow = nil
            return
        }

        guard runtimeMode.shouldStartSelectionMonitoring else {
            return
        }

        coordinator.stop()
    }

    private func showUITestWindow() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 360, height: 220),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.center()
        window.title = "Cue UI Test Mode"
        window.contentViewController = NSHostingController(
            rootView: Text("Cue UI Test Mode")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        )
        window.makeKeyAndOrderFront(nil)
        NSApplication.shared.activate()
        uiTestWindow = window
    }
}
