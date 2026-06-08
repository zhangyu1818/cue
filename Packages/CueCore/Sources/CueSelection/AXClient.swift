import AppKit
import ApplicationServices
import CueShared
import Foundation

public protocol AXClientProtocol: Sendable {
    func focusedElement() -> AXUIElement?
    func processIdentifier(for element: AXUIElement) -> pid_t
    func bundleIdentifier(for processIdentifier: pid_t) -> String?
    func stringAttribute(_ attribute: CFString, on element: AXUIElement) -> String?
    func rangeAttribute(_ attribute: CFString, on element: AXUIElement) -> TextSelectionRange?
    func rangeArrayAttribute(_ attribute: CFString, on element: AXUIElement) -> [TextSelectionRange]
    func pointAttribute(_ attribute: CFString, on element: AXUIElement) -> CGPoint?
    func sizeAttribute(_ attribute: CFString, on element: AXUIElement) -> CGSize?
    func rawAttribute(_ attribute: CFString, on element: AXUIElement) -> AnyObject?
    func string(for range: TextSelectionRange, on element: AXUIElement) -> String?
    func rect(for range: TextSelectionRange, on element: AXUIElement) -> CGRect?
    func attributedString(forTextMarkerRange markerRange: AnyObject, on element: AXUIElement) -> NSAttributedString?
    func rect(forTextMarkerRange markerRange: AnyObject, on element: AXUIElement) -> CGRect?
}

public struct AXClient: AXClientProtocol, Sendable {
    public init() {}

    public func focusedElement() -> AXUIElement? {
        let systemWideElement = AXUIElementCreateSystemWide()
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(
            systemWideElement,
            kAXFocusedUIElementAttribute as CFString,
            &value
        )

        guard result == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }

        return unsafeDowncast(value, to: AXUIElement.self)
    }

    public func processIdentifier(for element: AXUIElement) -> pid_t {
        var processIdentifier: pid_t = 0
        AXUIElementGetPid(element, &processIdentifier)
        return processIdentifier
    }

    public func bundleIdentifier(for processIdentifier: pid_t) -> String? {
        NSRunningApplication(processIdentifier: processIdentifier)?.bundleIdentifier
    }

    public func stringAttribute(_ attribute: CFString, on element: AXUIElement) -> String? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard result == .success else {
            return nil
        }
        return value as? String
    }

    public func rangeAttribute(_ attribute: CFString, on element: AXUIElement) -> TextSelectionRange? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard result == .success, let value else {
            return nil
        }
        return range(from: value)
    }

    public func rangeArrayAttribute(_ attribute: CFString, on element: AXUIElement) -> [TextSelectionRange] {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard result == .success, let values = value as? [Any] else {
            return []
        }
        return values.compactMap(range(from:))
    }

    public func pointAttribute(_ attribute: CFString, on element: AXUIElement) -> CGPoint? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard result == .success, let value else {
            return nil
        }
        return point(from: value)
    }

    public func sizeAttribute(_ attribute: CFString, on element: AXUIElement) -> CGSize? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard result == .success, let value else {
            return nil
        }
        return size(from: value)
    }

    public func rawAttribute(_ attribute: CFString, on element: AXUIElement) -> AnyObject? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard result == .success, let value else {
            return nil
        }
        return value as AnyObject
    }

    public func string(for range: TextSelectionRange, on element: AXUIElement) -> String? {
        var cfRange = CFRange(location: range.location, length: range.length)
        guard let parameter = AXValueCreate(.cfRange, &cfRange) else {
            return nil
        }

        var value: CFTypeRef?
        let result = AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXStringForRangeParameterizedAttribute as CFString,
            parameter,
            &value
        )
        guard result == .success else {
            return nil
        }
        return value as? String
    }

    public func rect(for range: TextSelectionRange, on element: AXUIElement) -> CGRect? {
        var cfRange = CFRange(location: range.location, length: range.length)
        guard let parameter = AXValueCreate(.cfRange, &cfRange) else {
            return nil
        }

        var value: CFTypeRef?
        let result = AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXBoundsForRangeParameterizedAttribute as CFString,
            parameter,
            &value
        )
        guard result == .success, let value else {
            return nil
        }
        return rect(from: value)
    }

    public func attributedString(
        forTextMarkerRange markerRange: AnyObject,
        on element: AXUIElement
    ) -> NSAttributedString? {
        var value: CFTypeRef?
        let result = AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXAttributedStringForTextMarkerRangeParameterizedAttribute as CFString,
            markerRange,
            &value
        )
        guard result == .success else {
            return nil
        }
        return value as? NSAttributedString
    }

    public func rect(forTextMarkerRange markerRange: AnyObject, on element: AXUIElement) -> CGRect? {
        var value: CFTypeRef?
        let result = AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXBoundsForTextMarkerRangeParameterizedAttribute as CFString,
            markerRange,
            &value
        )
        guard result == .success, let value else {
            return nil
        }
        return rect(from: value)
    }

    private func range(from value: Any) -> TextSelectionRange? {
        guard let axValue = axValue(from: value) else {
            return nil
        }
        var range = CFRange()
        guard AXValueGetType(axValue) == .cfRange, AXValueGetValue(axValue, .cfRange, &range) else {
            return nil
        }
        return TextSelectionRange(location: range.location, length: range.length)
    }

    private func point(from value: Any) -> CGPoint? {
        guard let axValue = axValue(from: value) else {
            return nil
        }
        var point = CGPoint.zero
        guard AXValueGetType(axValue) == .cgPoint, AXValueGetValue(axValue, .cgPoint, &point) else {
            return nil
        }
        return point
    }

    private func size(from value: Any) -> CGSize? {
        guard let axValue = axValue(from: value) else {
            return nil
        }
        var size = CGSize.zero
        guard AXValueGetType(axValue) == .cgSize, AXValueGetValue(axValue, .cgSize, &size) else {
            return nil
        }
        return size
    }

    private func rect(from value: Any) -> CGRect? {
        guard let axValue = axValue(from: value) else {
            return nil
        }
        var rect = CGRect.zero
        guard AXValueGetType(axValue) == .cgRect, AXValueGetValue(axValue, .cgRect, &rect) else {
            return nil
        }
        return rect
    }

    private func axValue(from value: Any) -> AXValue? {
        let object = value as AnyObject
        guard CFGetTypeID(object) == AXValueGetTypeID() else {
            return nil
        }

        return unsafeDowncast(object, to: AXValue.self)
    }
}
