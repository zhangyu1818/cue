import AppKit
import CueAppSupport
import SwiftUI

@main
struct CueApp: App {
    @NSApplicationDelegateAdaptor(CueApplicationDelegate.self) private var appDelegate
    @StateObject private var updater = UpdaterViewModel()

    var body: some Scene {
        MenuBarExtra(
            "Cue",
            systemImage: "text.quote",
            isInserted: .constant(appDelegate.runtimeMode.usesProductionScenes)
        ) {
            SettingsLink {
                Text("Settings")
            }

            Button("Check for Updates…") {
                updater.checkForUpdates()
            }
            .disabled(!updater.canCheckForUpdates)

            Divider()

            Button("Quit Cue") {
                NSApplication.shared.terminate(nil)
            }
        }
        Settings {
            if appDelegate.runtimeMode.usesProductionScenes {
                SettingsView(store: appDelegate.settingsStore, coordinator: appDelegate.coordinator)
            }
        }
    }
}
