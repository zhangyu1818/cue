import CoreGraphics
import Foundation

public struct AXCoordinateConverter: Equatable, Sendable {
    public let primaryScreenTop: CGFloat

    public init(primaryScreenTop: CGFloat) {
        self.primaryScreenTop = primaryScreenTop
    }

    public func toAppKit(axRect: CGRect) -> CGRect {
        CGRect(
            x: axRect.origin.x,
            y: primaryScreenTop - axRect.origin.y - axRect.height,
            width: axRect.width,
            height: axRect.height
        )
    }

    public func toAX(appKitRect: CGRect) -> CGRect {
        CGRect(
            x: appKitRect.origin.x,
            y: primaryScreenTop - appKitRect.origin.y - appKitRect.height,
            width: appKitRect.width,
            height: appKitRect.height
        )
    }

    public func toAppKit(axPoint: CGPoint) -> CGPoint {
        CGPoint(x: axPoint.x, y: primaryScreenTop - axPoint.y)
    }

    public func toAX(appKitPoint: CGPoint) -> CGPoint {
        CGPoint(x: appKitPoint.x, y: primaryScreenTop - appKitPoint.y)
    }
}
