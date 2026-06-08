import CueOverlaySupport
import Testing

struct EdgePlacementRegressionTests {
    @Test(.tags(.regression))
    func keepsResultVisibleNearBottomEdge() {
        let policy = OverlayPlacementPolicy(contentInset: 0)
        let frames = policy.frames(
            for: OverlayAnchor(rect: .init(x: 100, y: 10, width: 20, height: 12)),
            visibleFrame: .init(x: 0, y: 0, width: 400, height: 300)
        )

        #expect(frames.resultFrame.minY >= 0)
    }
}
