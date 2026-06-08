import CoreGraphics
import CueShared
import Foundation

public struct OverlayScreenCandidate: Equatable, Sendable {
    public let screenFrame: CGRect
    public let visibleFrame: CGRect

    public init(screenFrame: CGRect, visibleFrame: CGRect) {
        self.screenFrame = screenFrame
        self.visibleFrame = visibleFrame
    }
}

public struct OverlayScreenResolution: Equatable, Sendable {
    public let screen: OverlayScreenCandidate
    public let axAnchorRect: CGRect

    public init(screen: OverlayScreenCandidate, axAnchorRect: CGRect) {
        self.screen = screen
        self.axAnchorRect = axAnchorRect
    }
}

public struct OverlayScreenSelectionPolicy: Sendable {
    public init() {}

    public func resolve(
        axAnchorRect: CGRect,
        primaryScreenTop: CGFloat,
        screens: [OverlayScreenCandidate],
        mouseLocation: CGPoint?
    ) -> OverlayScreenResolution? {
        guard !screens.isEmpty else {
            return nil
        }

        let converter = AXCoordinateConverter(primaryScreenTop: primaryScreenTop)
        let appKitRect = converter.toAppKit(axRect: axAnchorRect)

        let scoredCandidate = screens
            .map { screen in
                let area = screen.screenFrame.intersection(appKitRect).area
                return (screen, area)
            }
            .max { lhs, rhs in
                lhs.1 < rhs.1
            }

        if let scoredCandidate, scoredCandidate.1 > 0 {
            return OverlayScreenResolution(screen: scoredCandidate.0, axAnchorRect: axAnchorRect)
        }

        guard
            let mouseLocation,
            let mouseScreen = screens.first(where: { $0.screenFrame.contains(mouseLocation) })
        else {
            return OverlayScreenResolution(screen: screens[0], axAnchorRect: axAnchorRect)
        }

        let mouseAnchor = CGRect(x: mouseLocation.x - 1, y: mouseLocation.y - 10, width: 2, height: 12)
        let fallbackAXRect = converter.toAX(appKitRect: mouseAnchor)
        return OverlayScreenResolution(screen: mouseScreen, axAnchorRect: fallbackAXRect)
    }
}

private extension CGRect {
    var area: CGFloat {
        guard !isNull, !isEmpty else {
            return 0
        }
        return width * height
    }
}
