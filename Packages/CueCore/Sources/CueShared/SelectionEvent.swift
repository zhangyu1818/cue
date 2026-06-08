import Foundation

public enum SelectionInvalidationReason: String, Equatable, Sendable, Codable {
    case selectionCleared
    case frontmostAppChanged
    case windowLostFocus
    case explicitDismiss
    case stabilizationFailed
}

public enum SelectionEvent: Equatable, Sendable {
    case available(SelectionSnapshot)
    case unavailable(SelectionSnapshot)
    case invalidated(SelectionInvalidationReason)
}
