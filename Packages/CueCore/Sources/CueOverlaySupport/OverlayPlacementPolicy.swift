import AppKit
import CoreGraphics
import CueShared
import Foundation

public enum OverlayPreferredSide: Sendable {
    case above
    case below
    case automatic
}

public struct AnchorPlacementContext: Sendable {
    public let axAnchorRect: CGRect
    public let primaryScreenTop: CGFloat
    public let screenFrame: CGRect
    public let visibleFrame: CGRect
    public let anchorConfidence: SelectionAnchorConfidence
    public let preferredSide: OverlayPreferredSide

    public init(
        axAnchorRect: CGRect,
        primaryScreenTop: CGFloat,
        screenFrame: CGRect,
        visibleFrame: CGRect,
        anchorConfidence: SelectionAnchorConfidence,
        preferredSide: OverlayPreferredSide
    ) {
        self.axAnchorRect = axAnchorRect
        self.primaryScreenTop = primaryScreenTop
        self.screenFrame = screenFrame
        self.visibleFrame = visibleFrame
        self.anchorConfidence = anchorConfidence
        self.preferredSide = preferredSide
    }
}

public struct OverlayPlacementPolicy: Sendable {
    public let menuSize: CGSize
    public let loadingSize: CGSize
    public let resultSize: CGSize
    public let resultMaxHeight: CGFloat
    public let spacing: CGFloat
    public let contentInset: CGFloat

    public init(
        menuSize: CGSize = CGSize(width: 108, height: 30),
        loadingSize: CGSize = CGSize(width: 180, height: 36),
        resultSize: CGSize = CGSize(width: 320, height: 180),
        resultMaxHeight: CGFloat = 400,
        spacing: CGFloat = 12,
        contentInset: CGFloat = OverlayMetrics.contentInset
    ) {
        self.menuSize = menuSize
        self.loadingSize = loadingSize
        self.resultSize = resultSize
        self.resultMaxHeight = resultMaxHeight
        self.spacing = spacing
        self.contentInset = contentInset
    }

    public func frames(
        for context: AnchorPlacementContext,
        resultContentHeight: CGFloat? = nil,
        menuContentWidth: CGFloat? = nil
    ) -> OverlayFrames {
        let converter = AXCoordinateConverter(primaryScreenTop: context.primaryScreenTop)
        let anchorRect = converter.toAppKit(axRect: context.axAnchorRect)
        let anchor = OverlayAnchor(rect: anchorRect)
        let effectiveResultSize: CGSize
        if let contentHeight = resultContentHeight {
            let clamped = min(max(contentHeight, 60), resultMaxHeight)
            effectiveResultSize = CGSize(width: resultSize.width, height: clamped)
        } else {
            effectiveResultSize = resultSize
        }
        let effectiveMenuSize: CGSize?
        if let menuContentWidth {
            let clampedWidth = min(menuContentWidth, context.visibleFrame.width - 2 * spacing)
            effectiveMenuSize = CGSize(width: clampedWidth, height: menuSize.height)
        } else {
            effectiveMenuSize = nil
        }
        return frames(
            for: anchor,
            visibleFrame: context.visibleFrame,
            preferredSide: context.preferredSide,
            anchorConfidence: context.anchorConfidence,
            effectiveResultSize: effectiveResultSize,
            effectiveMenuSize: effectiveMenuSize
        )
    }

    public func frames(for anchor: OverlayAnchor, visibleFrame: CGRect) -> OverlayFrames {
        frames(
            for: anchor,
            visibleFrame: visibleFrame,
            preferredSide: .automatic,
            anchorConfidence: .high
        )
    }

    private func frames(
        for anchor: OverlayAnchor,
        visibleFrame: CGRect,
        preferredSide: OverlayPreferredSide,
        anchorConfidence: SelectionAnchorConfidence,
        effectiveResultSize: CGSize? = nil,
        effectiveMenuSize: CGSize? = nil
    ) -> OverlayFrames {
        let resolvedResultSize = effectiveResultSize ?? resultSize
        let resolvedMenuSize = effectiveMenuSize ?? menuSize
        let windowFrame: (CGSize) -> CGRect = { contentSize in
            let contentRect = frame(
                size: contentSize,
                anchorRect: anchor.rect,
                visibleFrame: visibleFrame,
                preferredSide: preferredSide,
                anchorConfidence: anchorConfidence
            )
            return contentRect.insetBy(dx: -contentInset, dy: -contentInset).integral
        }
        return OverlayFrames(
            menuFrame: windowFrame(resolvedMenuSize),
            loadingFrame: windowFrame(loadingSize),
            resultFrame: windowFrame(resolvedResultSize)
        )
    }

    private func frame(
        size: CGSize,
        anchorRect: CGRect,
        visibleFrame: CGRect,
        preferredSide: OverlayPreferredSide,
        anchorConfidence: SelectionAnchorConfidence
    ) -> CGRect {
        let originX = clampedX(
            for: anchorRect,
            visibleFrame: visibleFrame,
            width: size.width,
            anchorConfidence: anchorConfidence
        )
        let originY = preferredY(
            for: anchorRect,
            visibleFrame: visibleFrame,
            size: size,
            preferredSide: preferredSide,
            anchorConfidence: anchorConfidence
        )
        return CGRect(origin: CGPoint(x: originX, y: originY), size: size)
    }

    public func estimateResultHeight(for text: String) -> CGFloat {
        let font = NSFont.systemFont(ofSize: 13)
        let contentWidth = resultSize.width - 28
        let textRect = (text as NSString).boundingRect(
            with: CGSize(width: contentWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font]
        )
        let copyButtonHeight: CGFloat = 38
        let verticalPadding: CGFloat = 28
        return ceil(textRect.height) + copyButtonHeight + verticalPadding
    }

    public func estimateMenuWidth(for titles: [String]) -> CGFloat {
        guard !titles.isEmpty else { return menuSize.width }
        let font = NSFont.systemFont(ofSize: 12, weight: .medium)
        let buttonWidths = titles.map { title -> CGFloat in
            let textRect = (title as NSString).boundingRect(
                with: CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude),
                options: [.usesLineFragmentOrigin, .usesFontLeading],
                attributes: [.font: font]
            )
            return ceil(textRect.width) + 20
        }
        let separators = CGFloat(titles.count - 1) * 1
        return buttonWidths.reduce(0, +) + separators
    }

    private func clampedX(
        for anchorRect: CGRect,
        visibleFrame: CGRect,
        width: CGFloat,
        anchorConfidence: SelectionAnchorConfidence
    ) -> CGFloat {
        let preferredX: CGFloat = switch anchorConfidence {
        case .high, .medium:
            anchorRect.midX - width / 2
        case .low:
            anchorRect.minX
        }
        let minX = visibleFrame.minX + spacing
        let maxX = visibleFrame.maxX - width - spacing
        return min(max(preferredX, minX), maxX)
    }

    private func preferredY(
        for anchorRect: CGRect,
        visibleFrame: CGRect,
        size: CGSize,
        preferredSide: OverlayPreferredSide,
        anchorConfidence: SelectionAnchorConfidence
    ) -> CGFloat {
        let aboveY = anchorRect.maxY + spacing
        let belowY = anchorRect.minY - size.height - spacing

        let preferredOrder: [OverlayPreferredSide] = switch preferredSide {
        case .above:
            [.above, .below]
        case .below:
            [.below, .above]
        case .automatic:
            anchorConfidence == .low ? [.below, .above] : [.above, .below]
        }

        for side in preferredOrder {
            switch side {
            case .above where aboveY + size.height <= visibleFrame.maxY:
                return aboveY
            case .below where belowY >= visibleFrame.minY:
                return belowY
            case .automatic:
                continue
            default:
                break
            }
        }

        let fallback = visibleFrame.maxY - size.height - spacing
        return max(visibleFrame.minY + spacing, fallback)
    }
}
