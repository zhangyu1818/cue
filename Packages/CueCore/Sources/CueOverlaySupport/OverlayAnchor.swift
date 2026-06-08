import CoreGraphics
import Foundation

public struct OverlayAnchor: Equatable, Sendable {
    public let rect: CGRect

    public init(rect: CGRect) {
        self.rect = rect
    }
}

public struct OverlayFrames: Equatable, Sendable {
    public let menuFrame: CGRect
    public let loadingFrame: CGRect
    public let resultFrame: CGRect

    public init(menuFrame: CGRect, loadingFrame: CGRect, resultFrame: CGRect) {
        self.menuFrame = menuFrame
        self.loadingFrame = loadingFrame
        self.resultFrame = resultFrame
    }
}
