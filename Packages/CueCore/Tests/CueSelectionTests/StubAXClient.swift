import AppKit
import ApplicationServices
@testable import CueSelection
import CueShared
import Foundation

struct StubAXClient: AXClientProtocol {
    final class MarkerRange: NSObject, @unchecked Sendable {
        let id: String

        init(id: String) {
            self.id = id
        }

        override func isEqual(_ object: Any?) -> Bool {
            guard let object = object as? MarkerRange else {
                return false
            }
            return id == object.id
        }

        override var hash: Int {
            id.hashValue
        }
    }

    var selectedText: String?
    var selectedRange: TextSelectionRange?
    var selectedRanges: [TextSelectionRange]
    var stringsForRanges: [TextSelectionRange: String]
    var boundsForRanges: [TextSelectionRange: CGRect]
    var selectedTextMarkerRange: MarkerRange?
    var textMarkerString: String?
    var boundsForTextMarkerRange: CGRect?
    var elementPosition: CGPoint?
    var elementSize: CGSize?
    var bundleID: String?

    init(
        selectedText: String? = nil,
        selectedRange: TextSelectionRange? = nil,
        selectedRanges: [TextSelectionRange] = [],
        stringsForRanges: [TextSelectionRange: String] = [:],
        boundsForRanges: [TextSelectionRange: CGRect] = [:],
        selectedTextMarkerRange: MarkerRange? = nil,
        attributedStringForTextMarkerRange: NSAttributedString? = nil,
        boundsForTextMarkerRange: CGRect? = nil,
        elementPosition: CGPoint? = nil,
        elementSize: CGSize? = nil,
        bundleID: String? = nil
    ) {
        self.selectedText = selectedText
        self.selectedRange = selectedRange
        self.selectedRanges = selectedRanges
        self.stringsForRanges = stringsForRanges
        self.boundsForRanges = boundsForRanges
        self.selectedTextMarkerRange = selectedTextMarkerRange
        textMarkerString = attributedStringForTextMarkerRange?.string
        self.boundsForTextMarkerRange = boundsForTextMarkerRange
        self.elementPosition = elementPosition
        self.elementSize = elementSize
        self.bundleID = bundleID
    }

    func focusedElement() -> AXUIElement? {
        AXUIElementCreateApplication(1)
    }

    func processIdentifier(for element: AXUIElement) -> pid_t {
        1
    }

    func bundleIdentifier(for processIdentifier: pid_t) -> String? {
        bundleID
    }

    func stringAttribute(_ attribute: CFString, on element: AXUIElement) -> String? {
        if attribute as String == kAXSelectedTextAttribute as String {
            return selectedText
        }
        return nil
    }

    func rangeAttribute(_ attribute: CFString, on element: AXUIElement) -> TextSelectionRange? {
        if attribute as String == kAXSelectedTextRangeAttribute as String {
            return selectedRange
        }
        return nil
    }

    func rangeArrayAttribute(_ attribute: CFString, on element: AXUIElement) -> [TextSelectionRange] {
        if attribute as String == kAXSelectedTextRangesAttribute as String {
            return selectedRanges
        }
        return []
    }

    func pointAttribute(_ attribute: CFString, on element: AXUIElement) -> CGPoint? {
        if attribute as String == kAXPositionAttribute as String {
            return elementPosition
        }
        return nil
    }

    func sizeAttribute(_ attribute: CFString, on element: AXUIElement) -> CGSize? {
        if attribute as String == kAXSizeAttribute as String {
            return elementSize
        }
        return nil
    }

    func rawAttribute(_ attribute: CFString, on element: AXUIElement) -> AnyObject? {
        if attribute as String == kAXSelectedTextMarkerRangeAttribute as String {
            return selectedTextMarkerRange
        }
        return nil
    }

    func string(for range: TextSelectionRange, on element: AXUIElement) -> String? {
        stringsForRanges[range]
    }

    func rect(for range: TextSelectionRange, on element: AXUIElement) -> CGRect? {
        boundsForRanges[range]
    }

    func attributedString(forTextMarkerRange markerRange: AnyObject, on element: AXUIElement) -> NSAttributedString? {
        guard markerRange.isEqual(selectedTextMarkerRange) else {
            return nil
        }
        guard let textMarkerString else {
            return nil
        }
        return NSAttributedString(string: textMarkerString)
    }

    func rect(forTextMarkerRange markerRange: AnyObject, on element: AXUIElement) -> CGRect? {
        guard markerRange.isEqual(selectedTextMarkerRange) else {
            return nil
        }
        return boundsForTextMarkerRange
    }
}
