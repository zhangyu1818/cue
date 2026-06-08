import AppKit
import CueOverlaySupport
import SwiftUI
import Testing

@MainActor
struct OverlayPanelHostTests {
    @Test
    func overlayPanelNeverBecomesKeyOrMain() {
        let panel = OverlayPanelHost<EmptyView>.makePanel()

        #expect(panel.canBecomeKey == false)
        #expect(panel.canBecomeMain == false)
        #expect(panel.styleMask.contains(.nonactivatingPanel))
        #expect(panel.hasShadow == false)
    }

    @Test
    func rapidShowHideShowKeepsPanelVisible() {
        let host = OverlayPanelHost<EmptyView>()
        let frame = CGRect(x: 0, y: 0, width: 100, height: 40)

        host.show(frame: frame, rootView: EmptyView())
        host.hide()
        host.show(frame: frame, rootView: EmptyView())

        let deadline = Date().addingTimeInterval(0.5)
        while Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.02))
        }

        #expect(host.panel.isVisible)
        #expect(host.panel.alphaValue == 1)
    }

    @Test
    func transparentInsetDoesNotCountAsInsideOverlay() {
        let host = OverlayPanelHost<EmptyView>()
        let frame = CGRect(x: 100, y: 100, width: 120, height: 80)

        host.show(frame: frame, contentInset: 12, rootView: EmptyView())

        #expect(host.contains(point: CGPoint(x: 105, y: 140)) == false)
        #expect(host.contains(point: CGPoint(x: 120, y: 140)) == true)
    }
}
