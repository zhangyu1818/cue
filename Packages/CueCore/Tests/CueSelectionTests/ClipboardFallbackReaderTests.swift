import AppKit
@testable import CueSelection
import Foundation
import Testing

@MainActor
@Suite(.serialized)
struct ClipboardFallbackReaderTests {
    @Test
    func prefersMenuCopyAndRestoresPasteboard() async throws {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name(UUID().uuidString))
        let originalItem = NSPasteboardItem()
        originalItem.setString("original", forType: .string)
        originalItem.setData(Data([0x0A, 0x0B]), forType: NSPasteboard.PasteboardType("com.example.binary"))
        pasteboard.clearContents()
        pasteboard.writeObjects([originalItem])

        let commands = StubClipboardCommands(
            onMenuCopy: {
                let copied = NSPasteboardItem()
                copied.setString("selected", forType: .string)
                pasteboard.clearContents()
                pasteboard.writeObjects([copied])
                return true
            }
        )
        let volume = StubAlertVolumeControl(initialVolume: 50)
        let reader = ClipboardFallbackReader(
            pasteboard: pasteboard,
            commands: commands,
            volumeControl: volume,
            timeout: .milliseconds(40),
            pollInterval: .milliseconds(10)
        )

        let result = await reader.readSelection()

        #expect(result == ClipboardSelectionResult(text: "selected", source: .menuCopy))
        #expect(commands.invocations == [.menuCopy])
        #expect(volume.setVolumeCalls.isEmpty)
        let restoredItems = try #require(pasteboard.pasteboardItems)
        #expect(restoredItems.count == 1)
        #expect(restoredItems[0].string(forType: .string) == "original")
        #expect(
            restoredItems[0].data(forType: NSPasteboard.PasteboardType("com.example.binary")) ==
                Data([0x0A, 0x0B])
        )
    }

    @Test
    func fallsBackToCommandCopyWithMutedVolumeWhenMenuCopyFails() async {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name(UUID().uuidString))
        pasteboard.clearContents()
        pasteboard.setString("original", forType: .string)

        let commands = StubClipboardCommands(
            onMenuCopy: { true },
            onCommandCopy: {
                let copied = NSPasteboardItem()
                copied.setString("selected", forType: .string)
                pasteboard.clearContents()
                pasteboard.writeObjects([copied])
                return true
            }
        )
        let volume = StubAlertVolumeControl(initialVolume: 75)
        let reader = ClipboardFallbackReader(
            pasteboard: pasteboard,
            commands: commands,
            volumeControl: volume,
            timeout: .milliseconds(40),
            pollInterval: .milliseconds(10)
        )

        let result = await reader.readSelection()

        #expect(result == ClipboardSelectionResult(text: "selected", source: .commandCopy))
        #expect(commands.invocations == [.menuCopy, .commandCopy])
        #expect(volume.setVolumeCalls == [0, 75])
        #expect(pasteboard.string(forType: .string) == "original")
    }

    @Test
    func returnsNilAndRestoresVolumeWhenBothCopyStrategiesFail() async {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name(UUID().uuidString))
        pasteboard.clearContents()
        pasteboard.setString("original", forType: .string)

        let commands = StubClipboardCommands(
            onMenuCopy: { true },
            onCommandCopy: { true }
        )
        let volume = StubAlertVolumeControl(initialVolume: 60)
        let reader = ClipboardFallbackReader(
            pasteboard: pasteboard,
            commands: commands,
            volumeControl: volume,
            timeout: .milliseconds(40),
            pollInterval: .milliseconds(10)
        )

        let result = await reader.readSelection()

        #expect(result == nil)
        #expect(commands.invocations == [.menuCopy, .commandCopy])
        #expect(volume.setVolumeCalls == [0, 60])
        #expect(pasteboard.string(forType: .string) == "original")
    }

    @Test
    func fallsBackToCommandCopyWithoutMutingWhenVolumeReadFails() async {
        let pasteboard = NSPasteboard(name: NSPasteboard.Name(UUID().uuidString))
        pasteboard.clearContents()
        pasteboard.setString("original", forType: .string)

        let commands = StubClipboardCommands(
            onMenuCopy: { true },
            onCommandCopy: {
                let copied = NSPasteboardItem()
                copied.setString("selected", forType: .string)
                pasteboard.clearContents()
                pasteboard.writeObjects([copied])
                return true
            }
        )
        let volume = StubAlertVolumeControl(initialVolume: nil)
        let reader = ClipboardFallbackReader(
            pasteboard: pasteboard,
            commands: commands,
            volumeControl: volume,
            timeout: .milliseconds(40),
            pollInterval: .milliseconds(10)
        )

        let result = await reader.readSelection()

        #expect(result == ClipboardSelectionResult(text: "selected", source: .commandCopy))
        #expect(commands.invocations == [.menuCopy, .commandCopy])
        #expect(volume.setVolumeCalls.isEmpty)
    }
}

@MainActor
private final class StubClipboardCommands: SelectionClipboardCommanding {
    enum Invocation: Equatable {
        case menuCopy
        case commandCopy
    }

    private let onMenuCopy: @MainActor () -> Bool
    private let onCommandCopy: @MainActor () -> Bool
    private(set) var invocations: [Invocation] = []

    init(
        onMenuCopy: @escaping @MainActor () -> Bool,
        onCommandCopy: @escaping @MainActor () -> Bool = { false }
    ) {
        self.onMenuCopy = onMenuCopy
        self.onCommandCopy = onCommandCopy
    }

    func performMenuCopy() -> Bool {
        invocations.append(.menuCopy)
        return onMenuCopy()
    }

    func performCommandCopy() -> Bool {
        invocations.append(.commandCopy)
        return onCommandCopy()
    }
}

private final class StubAlertVolumeControl: AlertVolumeControlling, @unchecked Sendable {
    private let initialVolume: Int?
    private(set) var setVolumeCalls: [Int] = []

    init(initialVolume: Int?) {
        self.initialVolume = initialVolume
    }

    func currentAlertVolume() -> Int? {
        initialVolume
    }

    func setAlertVolume(_ value: Int) {
        setVolumeCalls.append(value)
    }
}
