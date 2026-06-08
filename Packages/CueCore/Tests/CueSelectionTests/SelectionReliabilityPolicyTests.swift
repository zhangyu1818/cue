import CueSelection
import CueShared
import Testing

struct SelectionReliabilityPolicyTests {
    @Test
    func reportsMissingBoundsWhenAnchorIsUnavailable() {
        let policy = SelectionReliabilityPolicy()
        let reliability = policy.reliability(
            for: SelectionSnapshotComponents(
                selectedText: "Hello",
                selectedRange: TextSelectionRange(location: 0, length: 5),
                anchorRect: nil,
                isTrusted: true
            )
        )

        #expect(reliability == .missingBounds)
    }
}
