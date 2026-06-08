import AppKit
import SwiftUI

public final class OverlayPanel: NSPanel {
    override public var canBecomeKey: Bool {
        false
    }

    override public var canBecomeMain: Bool {
        false
    }

    @objc(_hasActiveAppearance)
    dynamic func hasActiveAppearance() -> Bool {
        true
    }

    @objc(_hasActiveAppearanceIgnoringKeyFocus)
    dynamic func hasActiveAppearanceIgnoringKeyFocus() -> Bool {
        true
    }

    @objc(_hasActiveControls)
    dynamic func hasActiveControls() -> Bool {
        true
    }

    @objc(_hasKeyAppearance)
    dynamic func hasKeyAppearance() -> Bool {
        true
    }

    @objc(_hasMainAppearance)
    dynamic func hasMainAppearance() -> Bool {
        true
    }
}

@MainActor
public final class OverlayPanelHost<Content: View> {
    public let panel: NSPanel
    public private(set) var isPresented = false
    private var hideGeneration = 0
    private var currentContentInset: CGFloat = 0

    public init(panel: NSPanel? = nil) {
        self.panel = panel ?? Self.makePanel()
    }

    public func show(
        frame: CGRect,
        contentInset: CGFloat = OverlayMetrics.contentInset,
        rootView: Content
    ) {
        isPresented = true
        hideGeneration += 1
        currentContentInset = contentInset
        let appearing = !panel.isVisible
        updateContent(rootView)

        if appearing {
            panel.setFrame(frame, display: true)
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.15
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                self.panel.animator().alphaValue = 1
            }
        } else {
            panel.alphaValue = 1
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.15
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                self.panel.animator().setFrame(frame, display: true)
            }
        }
    }

    public func hide() {
        guard isPresented else { return }

        isPresented = false
        hideGeneration += 1
        let generation = hideGeneration
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.1
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            self.panel.animator().alphaValue = 0
        } completionHandler: {
            MainActor.assumeIsolated {
                guard generation == self.hideGeneration else { return }
                self.panel.orderOut(nil)
                self.panel.alphaValue = 1
            }
        }
    }

    public func contains(point: CGPoint) -> Bool {
        guard isPresented else { return false }

        let contentFrame = panel.frame.insetBy(dx: currentContentInset, dy: currentContentInset)
        return contentFrame.contains(point)
    }

    public static func makePanel() -> NSPanel {
        let panel = OverlayPanel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isReleasedWhenClosed = false
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.isOpaque = false
        panel.backgroundColor = .clear

        panel.hasShadow = false
        panel.isMovableByWindowBackground = false
        panel.hidesOnDeactivate = false
        return panel
    }

    private func updateContent(_ rootView: Content) {
        if let controller = panel.contentViewController as? NSHostingController<Content> {
            controller.rootView = rootView
        } else {
            panel.contentViewController = NSHostingController(rootView: rootView)
        }

        if let host = panel.contentView {
            host.wantsLayer = true
            host.layer?.backgroundColor = NSColor.clear.cgColor
        }
    }
}
