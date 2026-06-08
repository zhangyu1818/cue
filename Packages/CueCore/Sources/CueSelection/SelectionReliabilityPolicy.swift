import CoreGraphics
import CueShared
import Foundation

public struct SelectionSnapshotComponents: Equatable, Sendable {
    public let selectedText: String?
    public let selectedRange: TextSelectionRange?
    public let anchorRect: CGRect?
    public let isTrusted: Bool

    public init(
        selectedText: String?,
        selectedRange: TextSelectionRange?,
        anchorRect: CGRect?,
        isTrusted: Bool
    ) {
        self.selectedText = selectedText
        self.selectedRange = selectedRange
        self.anchorRect = anchorRect
        self.isTrusted = isTrusted
    }
}

public struct SelectionReliabilityPolicy: Sendable {
    public init() {}

    public func reliability(for components: SelectionSnapshotComponents) -> SelectionReliability {
        guard components.isTrusted else {
            return .untrusted
        }

        let text = components.selectedText?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !text.isEmpty else {
            return .missingText
        }

        guard let rect = components.anchorRect, !rect.isNull, !rect.isEmpty else {
            return .missingBounds
        }

        return .reliable
    }
}
