import AppKit
import ApplicationServices
import CoreGraphics
import Foundation

@MainActor
public protocol SelectionClipboardCommanding: Sendable {
    func performMenuCopy() -> Bool
    func performCommandCopy() -> Bool
}

public struct SystemClipboardCommands: SelectionClipboardCommanding, Sendable {
    public init() {}

    public func performCommandCopy() -> Bool {
        guard let source = CGEventSource(stateID: .combinedSessionState) else { return false }
        let key: CGKeyCode = 0x08
        guard
            let keyDown = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: true),
            let keyUp = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: false)
        else { return false }
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)
        return true
    }

    public func performMenuCopy() -> Bool {
        guard let application = NSWorkspace.shared.frontmostApplication else {
            return false
        }

        let applicationElement = AXUIElementCreateApplication(application.processIdentifier)
        guard let menuBar = elementAttribute(kAXMenuBarAttribute as CFString, on: applicationElement) else {
            return false
        }

        return pressCopyMenuItem(in: menuBar)
    }

    private func pressCopyMenuItem(in element: AXUIElement) -> Bool {
        if matchesCopyShortcut(element) {
            return AXUIElementPerformAction(element, kAXPressAction as CFString) == .success
        }

        for child in children(of: element) where pressCopyMenuItem(in: child) {
            return true
        }
        return false
    }

    private func matchesCopyShortcut(_ element: AXUIElement) -> Bool {
        guard stringAttribute(kAXRoleAttribute as CFString, on: element) == (kAXMenuItemRole as String) else {
            return false
        }

        guard let commandCharacter = stringAttribute(kAXMenuItemCmdCharAttribute as CFString, on: element)?
            .lowercased(),
            commandCharacter == "c"
        else {
            return false
        }

        guard boolAttribute(kAXEnabledAttribute as CFString, on: element) ?? false else {
            return false
        }

        let modifiers = intAttribute(kAXMenuItemCmdModifiersAttribute as CFString, on: element) ?? 0
        return modifiers == 0
    }

    private func elementAttribute(_ attribute: CFString, on element: AXUIElement) -> AXUIElement? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard result == .success, let value, CFGetTypeID(value) == AXUIElementGetTypeID() else {
            return nil
        }

        return unsafeDowncast(value, to: AXUIElement.self)
    }

    private func children(of element: AXUIElement) -> [AXUIElement] {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &value)
        guard result == .success, let values = value as? [AnyObject] else {
            return []
        }
        return values.compactMap { value in
            guard CFGetTypeID(value) == AXUIElementGetTypeID() else {
                return nil
            }

            return unsafeDowncast(value, to: AXUIElement.self)
        }
    }

    private func stringAttribute(_ attribute: CFString, on element: AXUIElement) -> String? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard result == .success else {
            return nil
        }
        return value as? String
    }

    private func boolAttribute(_ attribute: CFString, on element: AXUIElement) -> Bool? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard result == .success else {
            return nil
        }
        return value as? Bool
    }

    private func intAttribute(_ attribute: CFString, on element: AXUIElement) -> Int? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(element, attribute, &value)
        guard result == .success else {
            return nil
        }
        return (value as? NSNumber)?.intValue
    }
}
