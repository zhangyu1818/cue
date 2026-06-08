import CueShared
import Foundation

struct SelectionFingerprint: Equatable {
    let sourceAppPID: Int32
    let sourceBundleID: String?
    let selectedText: String
    let reliability: SelectionReliability
    let textSource: SelectionTextSource
    let anchorSource: SelectionAnchorSource
    let anchorConfidence: SelectionAnchorConfidence

    init(snapshot: SelectionSnapshot) {
        sourceAppPID = snapshot.sourceAppPID
        sourceBundleID = snapshot.sourceBundleID
        selectedText = snapshot.selectedText
        reliability = snapshot.reliability
        textSource = snapshot.textSource
        anchorSource = snapshot.anchorSource
        anchorConfidence = snapshot.anchorConfidence
    }
}

struct SelectionStabilizer {
    func event(
        from first: SelectionSnapshot,
        confirmedBy second: SelectionSnapshot,
        lastDelivered: SelectionFingerprint?
    ) -> SelectionEvent? {
        let firstFingerprint = SelectionFingerprint(snapshot: first)
        let secondFingerprint = SelectionFingerprint(snapshot: second)
        let trimmedText = first.selectedText.trimmingCharacters(in: .whitespacesAndNewlines)

        guard firstFingerprint == secondFingerprint else {
            return .invalidated(.stabilizationFailed)
        }

        if trimmedText.isEmpty {
            if lastDelivered != nil {
                return .invalidated(.selectionCleared)
            }
            return .unavailable(first)
        }

        guard lastDelivered != firstFingerprint else {
            return nil
        }

        if first.isReliable {
            return .available(first)
        }

        return .unavailable(first)
    }
}
