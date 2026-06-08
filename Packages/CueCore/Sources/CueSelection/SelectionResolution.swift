import ApplicationServices
import CueShared
import Foundation

public struct SelectionReadRequest: Sendable {
    public let preferredMouseAXPoint: CGPoint?
    public let gestureID: SelectionGestureID

    public init(
        preferredMouseAXPoint: CGPoint? = nil,
        gestureID: SelectionGestureID = SelectionGestureID()
    ) {
        self.preferredMouseAXPoint = preferredMouseAXPoint
        self.gestureID = gestureID
    }
}

public struct SelectionTextResolution: Equatable, Sendable {
    public let text: String?
    public let primaryRange: TextSelectionRange?
    public let ranges: [TextSelectionRange]
    public let source: SelectionTextSource

    public init(
        text: String?,
        primaryRange: TextSelectionRange?,
        ranges: [TextSelectionRange],
        source: SelectionTextSource
    ) {
        self.text = text
        self.primaryRange = primaryRange
        self.ranges = ranges
        self.source = source
    }
}

public struct SelectionAnchorResolution: Equatable, Sendable {
    public let rect: CGRect?
    public let source: SelectionAnchorSource
    public let confidence: SelectionAnchorConfidence

    public init(
        rect: CGRect?,
        source: SelectionAnchorSource,
        confidence: SelectionAnchorConfidence
    ) {
        self.rect = rect
        self.source = source
        self.confidence = confidence
    }
}

public protocol SelectionTextResolving: Sendable {
    func resolve(
        element: AXUIElement,
        bundleID: String?,
        capabilities: AppCapabilities,
        client: any AXClientProtocol
    ) -> SelectionTextResolution
}

public protocol SelectionAnchorResolving: Sendable {
    func resolve(
        element: AXUIElement,
        textResolution: SelectionTextResolution,
        preferredMouseAXPoint: CGPoint?,
        capabilities: AppCapabilities,
        client: any AXClientProtocol
    ) -> SelectionAnchorResolution
}

public struct SelectionTextResolver: SelectionTextResolving, Sendable {
    public init() {}

    public func resolve(
        element: AXUIElement,
        bundleID: String?,
        capabilities: AppCapabilities,
        client: any AXClientProtocol
    ) -> SelectionTextResolution {
        let selectedRanges = resolvedRanges(element: element, client: client)
        let primaryRange = selectedRanges.first

        if let selectedText = normalized(client.stringAttribute(kAXSelectedTextAttribute as CFString, on: element)) {
            return SelectionTextResolution(
                text: selectedText,
                primaryRange: primaryRange,
                ranges: selectedRanges,
                source: .axSelectedText
            )
        }

        let rangeTexts = selectedRanges.compactMap { range in
            normalized(client.string(for: range, on: element))
        }
        if !rangeTexts.isEmpty {
            return SelectionTextResolution(
                text: rangeTexts.joined(separator: "\n"),
                primaryRange: primaryRange,
                ranges: selectedRanges,
                source: .axSelectedTextRange
            )
        }

        if capabilities.supportsTextMarkers, let text = textMarkerText(element: element, client: client) {
            return SelectionTextResolution(
                text: text,
                primaryRange: primaryRange,
                ranges: selectedRanges,
                source: .axTextMarkerRange
            )
        }

        return SelectionTextResolution(
            text: nil,
            primaryRange: primaryRange,
            ranges: selectedRanges,
            source: .unknown
        )
    }

    private func resolvedRanges(
        element: AXUIElement,
        client: any AXClientProtocol
    ) -> [TextSelectionRange] {
        let ranges = client.rangeArrayAttribute(kAXSelectedTextRangesAttribute as CFString, on: element)
            .filter(\.isValid)
        if !ranges.isEmpty {
            return ranges
        }

        if let range = client.rangeAttribute(kAXSelectedTextRangeAttribute as CFString, on: element), range.isValid {
            return [range]
        }

        return []
    }

    private func normalized(_ text: String?) -> String? {
        guard let text else {
            return nil
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func textMarkerText(
        element: AXUIElement,
        client: any AXClientProtocol
    ) -> String? {
        guard let markerRange = client.rawAttribute(kAXSelectedTextMarkerRangeAttribute as CFString, on: element),
              let attributedString = client.attributedString(forTextMarkerRange: markerRange, on: element)
        else {
            return nil
        }
        return normalized(attributedString.string)
    }
}

public struct SelectionAnchorResolver: SelectionAnchorResolving, Sendable {
    public init() {}

    public func resolve(
        element: AXUIElement,
        textResolution: SelectionTextResolution,
        preferredMouseAXPoint: CGPoint?,
        capabilities: AppCapabilities,
        client: any AXClientProtocol
    ) -> SelectionAnchorResolution {
        if capabilities.supportsTextMarkers, let rect = textMarkerRect(element: element, client: client) {
            return SelectionAnchorResolution(
                rect: rect,
                source: .textMarkerBounds,
                confidence: .high
            )
        }

        if let rangeResolution = rangeResolution(
            element: element,
            textResolution: textResolution,
            capabilities: capabilities,
            client: client
        ) {
            return rangeResolution
        }

        if let elementOrMouseResolution = elementOrMouseResolution(
            element: element,
            preferredMouseAXPoint: preferredMouseAXPoint,
            client: client
        ) {
            return elementOrMouseResolution
        }

        return SelectionAnchorResolution(rect: nil, source: .unknown, confidence: .low)
    }

    private func valid(_ rect: CGRect?) -> CGRect? {
        guard let rect, !rect.isNull, !rect.isEmpty, rect.isFinite else {
            return nil
        }
        return rect
    }

    private func textMarkerRect(
        element: AXUIElement,
        client: any AXClientProtocol
    ) -> CGRect? {
        guard let markerRange = client.rawAttribute(kAXSelectedTextMarkerRangeAttribute as CFString, on: element) else {
            return nil
        }
        return valid(client.rect(forTextMarkerRange: markerRange, on: element))
    }

    private func elementFrame(
        element: AXUIElement,
        client: any AXClientProtocol
    ) -> CGRect? {
        guard let position = client.pointAttribute(kAXPositionAttribute as CFString, on: element),
              let size = client.sizeAttribute(kAXSizeAttribute as CFString, on: element)
        else {
            return nil
        }
        return valid(CGRect(origin: position, size: size))
    }

    private func union(of rects: [CGRect]) -> CGRect? {
        guard var unionRect = rects.first else {
            return nil
        }
        for rect in rects.dropFirst() {
            unionRect = unionRect.union(rect)
        }
        return unionRect
    }

    private func rangeResolution(
        element: AXUIElement,
        textResolution: SelectionTextResolution,
        capabilities: AppCapabilities,
        client: any AXClientProtocol
    ) -> SelectionAnchorResolution? {
        guard capabilities.supportsBoundsForRange else {
            return nil
        }

        let rangeRects = textResolution.ranges.compactMap { range in
            valid(client.rect(for: range, on: element))
        }
        guard let unionRect = union(of: rangeRects) else {
            return nil
        }

        let usesCaret = textResolution.ranges.allSatisfy { $0.length == 0 }
        return SelectionAnchorResolution(
            rect: unionRect,
            source: usesCaret ? .caretRect : .boundsForRange,
            confidence: usesCaret ? .medium : .high
        )
    }

    private func elementOrMouseResolution(
        element: AXUIElement,
        preferredMouseAXPoint: CGPoint?,
        client: any AXClientProtocol
    ) -> SelectionAnchorResolution? {
        if let mouseResolution = mousePointResolution(for: preferredMouseAXPoint) {
            if let rect = elementFrame(element: element, client: client) {
                if shouldUseElementFrame(
                    rect,
                    preferredMouseAXPoint: preferredMouseAXPoint
                ) {
                    return SelectionAnchorResolution(
                        rect: rect,
                        source: .elementFrame,
                        confidence: .medium
                    )
                }
            }

            return SelectionAnchorResolution(
                rect: mouseResolution.rect,
                source: mouseResolution.source,
                confidence: mouseResolution.confidence
            )
        }

        if let rect = elementFrame(element: element, client: client) {
            if shouldUseElementFrame(rect, preferredMouseAXPoint: nil) {
                return SelectionAnchorResolution(
                    rect: rect,
                    source: .elementFrame,
                    confidence: .medium
                )
            }
        }

        return nil
    }

    private func mousePointResolution(for preferredMouseAXPoint: CGPoint?) -> SelectionAnchorResolution? {
        guard let preferredMouseAXPoint else {
            return nil
        }
        return SelectionAnchorResolution(
            rect: CGRect(
                x: preferredMouseAXPoint.x - 1,
                y: preferredMouseAXPoint.y - 10,
                width: 2,
                height: 12
            ),
            source: .mousePoint,
            confidence: .low
        )
    }

    private func shouldUseElementFrame(
        _ rect: CGRect,
        preferredMouseAXPoint: CGPoint?
    ) -> Bool {
        guard preferredMouseAXPoint == nil else {
            return false
        }
        return rect.width <= 480 && rect.height <= 120
    }
}

private extension CGRect {
    var isFinite: Bool {
        origin.x.isFinite &&
            origin.y.isFinite &&
            size.width.isFinite &&
            size.height.isFinite
    }
}
