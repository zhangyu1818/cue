import AppKit
import CueShared
import Foundation
import os

private let clipLog = Logger(subsystem: "com.cue", category: "ClipboardFallback")

@MainActor
public protocol SelectionClipboardReading: Sendable {
    func readSelectedText() async -> String?
}

public struct ClipboardFallbackReader: SelectionClipboardReading, ClipboardSelectionResolving, Sendable {
    private let pasteboard: NSPasteboard
    private let commands: any SelectionClipboardCommanding
    private let volumeControl: any AlertVolumeControlling
    private let timeout: Duration
    private let pollInterval: Duration

    public init(
        pasteboard: NSPasteboard = .general,
        commands: any SelectionClipboardCommanding = SystemClipboardCommands(),
        volumeControl: any AlertVolumeControlling = SystemAlertVolumeControl(),
        timeout: Duration = .milliseconds(180),
        pollInterval: Duration = .milliseconds(20)
    ) {
        self.pasteboard = pasteboard
        self.commands = commands
        self.volumeControl = volumeControl
        self.timeout = timeout
        self.pollInterval = pollInterval
    }

    @MainActor
    public func readSelectedText() async -> String? {
        await readSelection()?.text
    }

    @MainActor
    public func readSelection() async -> ClipboardSelectionResult? {
        let snapshot = PasteboardSnapshot.capture(from: pasteboard)

        defer {
            restore(snapshot: snapshot)
        }

        let menuChangeCount = pasteboard.changeCount
        if commands.performMenuCopy() {
            if let result = await waitForPasteboardChange(
                previousChangeCount: menuChangeCount,
                source: .menuCopy
            ) {
                return result
            }
        }

        let commandResult = await volumeControl.withMutedAlertVolume {
            let commandChangeCount = pasteboard.changeCount
            guard commands.performCommandCopy() else { return nil as ClipboardSelectionResult? }
            return await waitForPasteboardChange(
                previousChangeCount: commandChangeCount,
                source: .commandCopy
            )
        }
        if let commandResult {
            return commandResult
        }

        clipLog.debug("Clipboard fallback: pasteboard unchanged")
        return nil
    }

    private func waitForPasteboardChange(
        previousChangeCount: Int,
        source: SelectionTextSource
    ) async -> ClipboardSelectionResult? {
        let maxPolls = Int(timeout.totalMilliseconds / pollInterval.totalMilliseconds)

        for _ in 0 ..< maxPolls {
            do {
                try await Task.sleep(for: pollInterval)
            } catch {
                return nil
            }

            if pasteboard.changeCount != previousChangeCount {
                if let text = nonEmptyPasteboardText() {
                    clipLog.debug("Clipboard fallback got text (\(text.count, privacy: .private) chars)")
                    return ClipboardSelectionResult(text: text, source: source)
                }
            }
        }

        return nil
    }

    private func restore(snapshot: PasteboardSnapshot?) {
        if let snapshot {
            snapshot.restore(to: pasteboard)
        } else {
            pasteboard.clearContents()
        }
    }

    private func nonEmptyPasteboardText() -> String? {
        guard let text = pasteboard.string(forType: .string) else {
            return nil
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : text
    }
}

private extension Duration {
    var totalMilliseconds: Double {
        let (seconds, attoseconds) = components
        return Double(seconds) * 1000 + Double(attoseconds) / 1_000_000_000_000_000
    }
}
