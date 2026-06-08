import AppKit
import CoreGraphics
import CueOverlaySupport
import CueShared
import Testing

struct OverlayPlacementPolicyTests {
    @Test
    func keepsFramesInsideVisibleBounds() {
        let policy = OverlayPlacementPolicy(
            menuSize: CGSize(width: 160, height: 40),
            resultSize: CGSize(width: 300, height: 180),
            spacing: 12,
            contentInset: 0
        )
        let screenFrame = CGRect(x: 0, y: 0, width: 800, height: 600)
        let visibleFrame = CGRect(x: 0, y: 0, width: 800, height: 600)
        let context = AnchorPlacementContext(
            axAnchorRect: CGRect(x: 760, y: 0, width: 30, height: 20),
            primaryScreenTop: 600,
            screenFrame: screenFrame,
            visibleFrame: visibleFrame,
            anchorConfidence: .high,
            preferredSide: .automatic
        )

        let frames = policy.frames(for: context)

        #expect(visibleFrame.contains(frames.menuFrame))
        #expect(visibleFrame.contains(frames.resultFrame))
    }

    @Test
    func convertsAXRectUsingPrimaryScreenTop() {
        let converter = AXCoordinateConverter(primaryScreenTop: 1117)
        let axRect = CGRect(x: 1500, y: 100, width: 80, height: 24)

        let appKitRect = converter.toAppKit(axRect: axRect)

        #expect(appKitRect.origin.x == 1500)
        #expect(appKitRect.origin.y == 993)
        #expect(appKitRect.size == CGSize(width: 80, height: 24))
    }

    @Test
    func lowConfidenceAnchorsPreferBelowPlacement() {
        let policy = OverlayPlacementPolicy(
            menuSize: CGSize(width: 160, height: 40),
            resultSize: CGSize(width: 300, height: 180),
            spacing: 12,
            contentInset: 0
        )
        let context = AnchorPlacementContext(
            axAnchorRect: CGRect(x: 200, y: 400, width: 20, height: 12),
            primaryScreenTop: 600,
            screenFrame: CGRect(x: 0, y: 0, width: 800, height: 600),
            visibleFrame: CGRect(x: 0, y: 0, width: 800, height: 600),
            anchorConfidence: .low,
            preferredSide: .automatic
        )

        let frames = policy.frames(for: context)
        let converter = AXCoordinateConverter(primaryScreenTop: 600)
        let anchorRect = converter.toAppKit(axRect: context.axAnchorRect)

        #expect(frames.menuFrame.maxY <= anchorRect.minY - 12)
    }

    @Test(arguments: [
        (CGFloat(10), CGFloat(60)),
        (CGFloat(10000), CGFloat(400))
    ])
    func clampsResultFrameHeightToBounds(contentHeight: CGFloat, expected: CGFloat) {
        let policy = OverlayPlacementPolicy(resultMaxHeight: 400, contentInset: 0)
        let context = AnchorPlacementContext(
            axAnchorRect: CGRect(x: 200, y: 300, width: 20, height: 12),
            primaryScreenTop: 1200,
            screenFrame: CGRect(x: 0, y: 0, width: 1200, height: 1200),
            visibleFrame: CGRect(x: 0, y: 0, width: 1200, height: 1200),
            anchorConfidence: .high,
            preferredSide: .automatic
        )

        let frames = policy.frames(for: context, resultContentHeight: contentHeight)

        #expect(frames.resultFrame.height == expected)
    }

    @Test
    func estimatedResultHeightGrowsWithLongerText() {
        let policy = OverlayPlacementPolicy()
        let short = policy.estimateResultHeight(for: "Hi")
        let long = policy.estimateResultHeight(
            for: String(repeating: "Long paragraph of text. ", count: 200)
        )

        #expect(long > short)
        #expect(short >= 60)
    }

    @Test
    func estimateMenuWidthReturnsDefaultForEmptyTitles() {
        let policy = OverlayPlacementPolicy(menuSize: CGSize(width: 108, height: 30))

        #expect(policy.estimateMenuWidth(for: []) == 108)
    }

    @Test
    func estimateMenuWidthForSingleTitleUsesMeasuredWidthPlusPadding() {
        let policy = OverlayPlacementPolicy()
        let title = "Translate"
        let expected = Self.measuredButtonWidth(title)

        let width = policy.estimateMenuWidth(for: [title])

        #expect(width >= 20)
        #expect(width == expected)
    }

    @Test
    func estimateMenuWidthForMultipleTitlesSumsButtonsPlusSeparators() {
        let policy = OverlayPlacementPolicy()
        let titles = ["Translate", "Summarize", "Explain"]
        let expected = titles.map(Self.measuredButtonWidth).reduce(0, +)
            + CGFloat(titles.count - 1) * 1

        #expect(policy.estimateMenuWidth(for: titles) == expected)
    }

    @Test
    func oversizedMenuContentWidthIsClampedInsideVisibleFrame() {
        let policy = OverlayPlacementPolicy(spacing: 12, contentInset: 0)
        let visibleFrame = CGRect(x: 0, y: 0, width: 800, height: 600)
        let context = AnchorPlacementContext(
            axAnchorRect: CGRect(x: 400, y: 300, width: 20, height: 12),
            primaryScreenTop: 600,
            screenFrame: visibleFrame,
            visibleFrame: visibleFrame,
            anchorConfidence: .high,
            preferredSide: .automatic
        )

        let frames = policy.frames(for: context, menuContentWidth: 5000)

        #expect(frames.menuFrame.width == visibleFrame.width - 2 * 12)
        #expect(frames.menuFrame.minX >= visibleFrame.minX)
        #expect(frames.menuFrame.maxX <= visibleFrame.maxX)
    }

    @Test
    func normalMenuContentWidthIsUsedWithoutAffectingOtherFrames() {
        let policy = OverlayPlacementPolicy(contentInset: 0)
        let visibleFrame = CGRect(x: 0, y: 0, width: 1200, height: 900)
        let context = AnchorPlacementContext(
            axAnchorRect: CGRect(x: 500, y: 400, width: 20, height: 12),
            primaryScreenTop: 900,
            screenFrame: visibleFrame,
            visibleFrame: visibleFrame,
            anchorConfidence: .high,
            preferredSide: .automatic
        )

        let baseline = policy.frames(for: context, resultContentHeight: 120)
        let withMenu = policy.frames(for: context, resultContentHeight: 120, menuContentWidth: 240)

        #expect(withMenu.menuFrame.width == 240)
        #expect(withMenu.loadingFrame == baseline.loadingFrame)
        #expect(withMenu.resultFrame == baseline.resultFrame)
    }

    @Test
    func contentInsetExpandsWindowFrameAroundCenteredContent() {
        let inset: CGFloat = 16
        let anchor = OverlayAnchor(rect: CGRect(x: 500, y: 400, width: 20, height: 12))
        let visibleFrame = CGRect(x: 0, y: 0, width: 1200, height: 900)
        let content = OverlayPlacementPolicy(contentInset: 0)
        let padded = OverlayPlacementPolicy(contentInset: inset)

        let contentFrames = content.frames(for: anchor, visibleFrame: visibleFrame)
        let paddedFrames = padded.frames(for: anchor, visibleFrame: visibleFrame)

        #expect(paddedFrames.menuFrame.width == contentFrames.menuFrame.width + 2 * inset)
        #expect(paddedFrames.menuFrame.height == contentFrames.menuFrame.height + 2 * inset)
        #expect(paddedFrames.menuFrame.insetBy(dx: inset, dy: inset) == contentFrames.menuFrame)
        #expect(paddedFrames.resultFrame.insetBy(dx: inset, dy: inset) == contentFrames.resultFrame)
        #expect(paddedFrames.loadingFrame.insetBy(dx: inset, dy: inset) == contentFrames.loadingFrame)
    }

    @Test
    func contentInsetKeepsVisibleContentAlignedForLowConfidenceAnchors() {
        let inset: CGFloat = 28
        let visibleFrame = CGRect(x: 0, y: 0, width: 500, height: 400)
        let context = AnchorPlacementContext(
            axAnchorRect: CGRect(x: 48, y: 168, width: 20, height: 12),
            primaryScreenTop: 400,
            screenFrame: visibleFrame,
            visibleFrame: visibleFrame,
            anchorConfidence: .low,
            preferredSide: .automatic
        )
        let content = OverlayPlacementPolicy(contentInset: 0)
        let padded = OverlayPlacementPolicy(contentInset: inset)

        let contentFrames = content.frames(for: context)
        let paddedFrames = padded.frames(for: context)

        #expect(paddedFrames.menuFrame.insetBy(dx: inset, dy: inset) == contentFrames.menuFrame)
        #expect(paddedFrames.resultFrame.insetBy(dx: inset, dy: inset) == contentFrames.resultFrame)
    }

    private static func measuredButtonWidth(_ title: String) -> CGFloat {
        let font = NSFont.systemFont(ofSize: 12, weight: .medium)
        let textRect = (title as NSString).boundingRect(
            with: CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font]
        )
        return ceil(textRect.width) + 20
    }
}
