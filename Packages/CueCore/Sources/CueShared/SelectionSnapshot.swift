import CoreGraphics
import Foundation

public struct SelectionGestureID: Equatable, Sendable, Codable {
    public let rawValue: UUID

    public init(rawValue: UUID = UUID()) {
        self.rawValue = rawValue
    }
}

public struct TextSelectionRange: Equatable, Hashable, Sendable, Codable {
    public let location: Int
    public let length: Int

    public init(location: Int, length: Int) {
        self.location = location
        self.length = length
    }

    public var isValid: Bool {
        location >= 0 && length > 0
    }
}

public enum SelectionReliability: String, Equatable, Sendable, Codable {
    case reliable
    case missingText
    case missingRange
    case missingBounds
    case unsupported
    case untrusted
}

public enum SelectionTextSource: String, Equatable, Sendable, Codable {
    case axSelectedText
    case axSelectedTextRange
    case axTextMarkerRange
    case menuCopy
    case commandCopy
    case unknown

    public var isFallback: Bool {
        switch self {
        case .menuCopy, .commandCopy:
            true
        case .axSelectedText, .axSelectedTextRange, .axTextMarkerRange, .unknown:
            false
        }
    }
}

public enum SelectionAnchorSource: String, Equatable, Sendable, Codable {
    case textMarkerBounds
    case boundsForRange
    case caretRect
    case elementFrame
    case mousePoint
    case unknown

    public var isFallback: Bool {
        switch self {
        case .caretRect, .elementFrame, .mousePoint:
            true
        case .textMarkerBounds, .boundsForRange, .unknown:
            false
        }
    }
}

public enum SelectionAnchorConfidence: String, Equatable, Sendable, Codable {
    case high
    case medium
    case low
}

public struct SelectionSnapshot: Equatable, Sendable {
    public let sourceAppPID: Int32
    public let sourceBundleID: String?
    public let capturedAt: Date
    public let selectedText: String
    public let selectedRange: TextSelectionRange?
    public let anchorRect: CGRect?
    public let reliability: SelectionReliability
    public let textSource: SelectionTextSource
    public let anchorSource: SelectionAnchorSource
    public let anchorConfidence: SelectionAnchorConfidence

    public let isTextualContext: Bool
    public let gestureID: SelectionGestureID

    public init(
        sourceAppPID: Int32,
        sourceBundleID: String?,
        capturedAt: Date,
        selectedText: String,
        selectedRange: TextSelectionRange?,
        anchorRect: CGRect?,
        reliability: SelectionReliability,
        textSource: SelectionTextSource = .unknown,
        anchorSource: SelectionAnchorSource = .unknown,
        anchorConfidence: SelectionAnchorConfidence = .high,
        isTextualContext: Bool = true,
        gestureID: SelectionGestureID = SelectionGestureID()
    ) {
        self.sourceAppPID = sourceAppPID
        self.sourceBundleID = sourceBundleID
        self.capturedAt = capturedAt
        self.selectedText = selectedText
        self.selectedRange = selectedRange
        self.anchorRect = anchorRect
        self.reliability = reliability
        self.textSource = textSource
        self.anchorSource = anchorSource
        self.anchorConfidence = anchorConfidence
        self.isTextualContext = isTextualContext
        self.gestureID = gestureID
    }

    public var isReliable: Bool {
        reliability == .reliable
    }

    public var isFallbackText: Bool {
        textSource.isFallback
    }

    public var isFallbackAnchor: Bool {
        anchorSource.isFallback || anchorConfidence == .low
    }
}
