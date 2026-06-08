import CoreGraphics
import CueOverlaySupport
import CueShared
import Testing

struct OverlayScreenSelectionPolicyTests {
    @Test
    func picksScreenWithLargestIntersectionArea() {
        let resolver = OverlayScreenSelectionPolicy()
        let screens = [
            OverlayScreenCandidate(
                screenFrame: CGRect(x: 0, y: 0, width: 800, height: 600),
                visibleFrame: CGRect(x: 0, y: 0, width: 800, height: 560)
            ),
            OverlayScreenCandidate(
                screenFrame: CGRect(x: 800, y: 0, width: 800, height: 600),
                visibleFrame: CGRect(x: 800, y: 0, width: 800, height: 560)
            )
        ]

        let resolution = resolver.resolve(
            axAnchorRect: CGRect(x: 760, y: 200, width: 120, height: 24),
            primaryScreenTop: 600,
            screens: screens,
            mouseLocation: nil
        )

        #expect(resolution?.screen.visibleFrame == screens[1].visibleFrame)
    }

    @Test
    func usesPrimaryScreenTopForSecondaryScreenAbove() throws {
        let resolver = OverlayScreenSelectionPolicy()
        let primary = OverlayScreenCandidate(
            screenFrame: CGRect(x: 0, y: 0, width: 1000, height: 800),
            visibleFrame: CGRect(x: 0, y: 0, width: 1000, height: 760)
        )
        let secondaryAbove = OverlayScreenCandidate(
            screenFrame: CGRect(x: 0, y: 800, width: 1000, height: 1200),
            visibleFrame: CGRect(x: 0, y: 840, width: 1000, height: 1160)
        )

        let resolution = try #require(
            resolver.resolve(
                axAnchorRect: CGRect(x: 100, y: -1000, width: 40, height: 20),
                primaryScreenTop: 800,
                screens: [primary, secondaryAbove],
                mouseLocation: nil
            )
        )

        #expect(resolution.screen.visibleFrame == secondaryAbove.visibleFrame)

        let converter = AXCoordinateConverter(primaryScreenTop: 800)
        let appKitRect = converter.toAppKit(axRect: resolution.axAnchorRect)
        #expect(appKitRect.origin.y == 1780)
        #expect(secondaryAbove.screenFrame.contains(appKitRect))
    }

    @Test
    func fallsBackToMouseScreenAndMouseAnchorWhenRectMissesAllScreens() throws {
        let resolver = OverlayScreenSelectionPolicy()
        let screens = [
            OverlayScreenCandidate(
                screenFrame: CGRect(x: 0, y: 0, width: 800, height: 600),
                visibleFrame: CGRect(x: 0, y: 0, width: 800, height: 560)
            ),
            OverlayScreenCandidate(
                screenFrame: CGRect(x: 800, y: 0, width: 800, height: 600),
                visibleFrame: CGRect(x: 800, y: 0, width: 800, height: 560)
            )
        ]

        let resolution = resolver.resolve(
            axAnchorRect: CGRect(x: 4000, y: 4000, width: 100, height: 20),
            primaryScreenTop: 600,
            screens: screens,
            mouseLocation: CGPoint(x: 1200, y: 300)
        )

        let selected = try #require(resolution)
        #expect(selected.screen.visibleFrame == screens[1].visibleFrame)

        let converter = AXCoordinateConverter(primaryScreenTop: 600)
        let converted = converter.toAppKit(axRect: selected.axAnchorRect)
        #expect(converted.origin.x == 1199)
        #expect(converted.origin.y == 290)
        #expect(converted.size == CGSize(width: 2, height: 12))
    }
}
