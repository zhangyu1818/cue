import CueShared
import Foundation

public struct ClipboardSelectionResult: Equatable, Sendable {
    public let text: String
    public let source: SelectionTextSource

    public init(text: String, source: SelectionTextSource) {
        self.text = text
        self.source = source
    }
}

@MainActor
public protocol ClipboardSelectionResolving: Sendable {
    func readSelection() async -> ClipboardSelectionResult?
}
