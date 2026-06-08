import CoreGraphics
import CueShared
import Testing

@Suite("AXCoordinateConverter", .tags(.coordinate))
struct AXCoordinateConverterTests {
    @Test("Single primary screen: AX rect flips against primary screen top")
    func primaryScreenRect() {
        let converter = AXCoordinateConverter(primaryScreenTop: 1080)
        let axRect = CGRect(x: 100, y: 40, width: 200, height: 30)

        let appKit = converter.toAppKit(axRect: axRect)

        #expect(appKit == CGRect(x: 100, y: 1080 - 40 - 30, width: 200, height: 30))
    }

    @Test("Secondary screen above primary: flipped Y stays referenced to primary top")
    func secondaryScreenAbove() {
        let converter = AXCoordinateConverter(primaryScreenTop: 1080)
        let axRect = CGRect(x: 50, y: -400, width: 120, height: 20)

        let appKit = converter.toAppKit(axRect: axRect)
        let expectedY: CGFloat = 1080 - -400 - 20

        #expect(appKit.origin.y == expectedY)
        #expect(appKit.origin.y == 1460)
    }

    @Test("Secondary screen below primary: flipped Y goes negative against primary top")
    func secondaryScreenBelow() {
        let converter = AXCoordinateConverter(primaryScreenTop: 1080)
        let axRect = CGRect(x: 50, y: 1500, width: 120, height: 20)

        let appKit = converter.toAppKit(axRect: axRect)
        let expectedY: CGFloat = 1080 - 1500 - 20

        #expect(appKit.origin.y == expectedY)
        #expect(appKit.origin.y == -440)
    }

    @Test("Differing screen heights do not change the flip basis")
    func differingScreenHeightUsesPrimaryTopOnly() {
        let converter = AXCoordinateConverter(primaryScreenTop: 1080)
        let axRect = CGRect(x: 0, y: 200, width: 10, height: 10)
        let wrongIfUsingSecondaryHeight: CGFloat = 768 - 200 - 10
        let expectedY: CGFloat = 1080 - 200 - 10

        let appKit = converter.toAppKit(axRect: axRect)

        #expect(appKit.origin.y == expectedY)
        #expect(appKit.origin.y != wrongIfUsingSecondaryHeight)
    }

    @Test("AX point flips against primary screen top")
    func axPointFlip() {
        let converter = AXCoordinateConverter(primaryScreenTop: 1080)
        let axPoint = CGPoint(x: 300, y: 250)

        let appKit = converter.toAppKit(axPoint: axPoint)

        #expect(appKit == CGPoint(x: 300, y: 1080 - 250))
    }

    @Test(
        "Rect round-trips losslessly across layouts",
        arguments: [
            (primaryTop: CGFloat(1080), rect: CGRect(x: 100, y: 40, width: 200, height: 30)),
            (primaryTop: CGFloat(1080), rect: CGRect(x: 50, y: -400, width: 120, height: 20)),
            (primaryTop: CGFloat(1080), rect: CGRect(x: 50, y: 1500, width: 120, height: 20)),
            (primaryTop: CGFloat(1440), rect: CGRect(x: 0, y: 0, width: 1, height: 1)),
            (primaryTop: CGFloat(900), rect: CGRect(x: -200, y: 720, width: 64, height: 18))
        ]
    )
    func rectRoundTrip(primaryTop: CGFloat, rect: CGRect) {
        let converter = AXCoordinateConverter(primaryScreenTop: primaryTop)

        let backToAX = converter.toAX(appKitRect: converter.toAppKit(axRect: rect))
        let backToAppKit = converter.toAppKit(axRect: converter.toAX(appKitRect: rect))

        #expect(backToAX == rect)
        #expect(backToAppKit == rect)
    }

    @Test(
        "Point round-trips losslessly across layouts",
        arguments: [
            (primaryTop: CGFloat(1080), point: CGPoint(x: 300, y: 250)),
            (primaryTop: CGFloat(1080), point: CGPoint(x: 0, y: -500)),
            (primaryTop: CGFloat(1440), point: CGPoint(x: 12.5, y: 2000)),
            (primaryTop: CGFloat(900), point: CGPoint(x: -64, y: 0))
        ]
    )
    func pointRoundTrip(primaryTop: CGFloat, point: CGPoint) {
        let converter = AXCoordinateConverter(primaryScreenTop: primaryTop)

        let backToAX = converter.toAX(appKitPoint: converter.toAppKit(axPoint: point))
        let backToAppKit = converter.toAppKit(axPoint: converter.toAX(appKitPoint: point))

        #expect(backToAX == point)
        #expect(backToAppKit == point)
    }

    @Test("X, width and height are preserved under conversion")
    func preservesXAndSize() {
        let converter = AXCoordinateConverter(primaryScreenTop: 1080)
        let axRect = CGRect(x: 73, y: 11, width: 256, height: 48)

        let appKit = converter.toAppKit(axRect: axRect)

        #expect(appKit.origin.x == axRect.origin.x)
        #expect(appKit.size == axRect.size)
    }
}
