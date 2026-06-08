import AppKit
import CueOverlaySupport
import CueShared
import CueTranslationDomain
import Foundation
import os
import SwiftUI

@MainActor
extension AppCoordinator {
    func consume(selectionEvent: SelectionEvent) {
        switch selectionEvent {
        case let .available(snapshot), let .unavailable(snapshot):
            let text = snapshot.selectedText.prefix(40)
            coordinatorLog.debug(
                "Selection event — reliable: \(snapshot.isReliable), text: \(text, privacy: .private)"
            )
        case let .invalidated(reason):
            coordinatorLog.debug("Selection invalidated: \(reason.rawValue)")
        }

        apply(selectionEvent: selectionEvent)
    }

    func render(_ state: SessionState) {
        coordinatorLog.debug("Render state: \(String(describing: state))")
        updateEventMonitors(for: state)

        loadingDelayTask?.cancel()
        loadingDelayTask = nil

        switch state {
        case .hidden:
            menuHost.hide()
            resultHost.hide()
        case let .menu(presentation):
            renderMenu(for: presentation)
        case let .loading(presentation):
            renderLoadingDeferred(for: presentation)
        case let .result(presentation, text):
            renderResult(for: presentation, text: text)
        case let .failure(presentation, message):
            renderFailure(for: presentation, message: message)
        }
    }

    private func renderMenu(for presentation: SessionPresentation) {
        let menuWidth = placementPolicy.estimateMenuWidth(for: settingsStore.prompts.map(\.name))
        guard let frames = frames(for: presentation.selection, menuContentWidth: menuWidth) else {
            coordinatorLog.warning("renderMenu: frames(for:) returned nil — hiding overlays")
            hideOverlays()
            return
        }

        coordinatorLog.info("Showing menu at \(NSStringFromRect(frames.menuFrame))")
        resultHost.hide()
        menuHost.show(
            frame: frames.menuFrame,
            contentInset: placementPolicy.contentInset,
            rootView: TranslateMenuView(
                presets: settingsStore.prompts,
                contentInset: placementPolicy.contentInset
            ) { preset in
                self.requestTranslation(preset: preset)
            }
        )
    }

    private func renderLoadingDeferred(for presentation: SessionPresentation) {
        menuHost.hide()
        loadingDelayTask = Task {
            try? await Task.sleep(for: .milliseconds(200))
            guard !Task.isCancelled else { return }
            guard let frames = frames(for: presentation.selection) else {
                hideOverlays()
                return
            }
            resultHost.show(
                frame: frames.loadingFrame,
                contentInset: placementPolicy.contentInset,
                rootView: TranslationResultView(
                    content: .loading,
                    contentInset: placementPolicy.contentInset,
                    onCopy: nil
                )
            )
        }
    }

    private func renderResult(for presentation: SessionPresentation, text: String) {
        let contentHeight = placementPolicy.estimateResultHeight(for: text)
        guard let frames = frames(for: presentation.selection, resultContentHeight: contentHeight) else {
            hideOverlays()
            return
        }

        menuHost.hide()
        resultHost.show(
            frame: frames.resultFrame,
            contentInset: placementPolicy.contentInset,
            rootView: TranslationResultView(
                content: .result(text),
                contentInset: placementPolicy.contentInset
            ) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(text, forType: .string)
            }
        )
    }

    private func renderFailure(for presentation: SessionPresentation, message: String) {
        guard let frames = frames(for: presentation.selection) else {
            hideOverlays()
            return
        }

        menuHost.hide()
        resultHost.show(
            frame: frames.resultFrame,
            contentInset: placementPolicy.contentInset,
            rootView: TranslationResultView(
                content: .failure(message),
                contentInset: placementPolicy.contentInset,
                onCopy: nil
            )
        )
    }

    private func hideOverlays() {
        menuHost.hide()
        resultHost.hide()
    }

    private func frames(
        for snapshot: SelectionSnapshot,
        resultContentHeight: CGFloat? = nil,
        menuContentWidth: CGFloat? = nil
    ) -> OverlayFrames? {
        guard let axRect = snapshot.anchorRect, !axRect.isNull, !axRect.isEmpty else {
            coordinatorLog.debug("frames: anchorRect missing or empty")
            return nil
        }

        let primaryScreenTop = primaryScreenTopProvider()
        let resolution = screenSelectionPolicy.resolve(
            axAnchorRect: axRect,
            primaryScreenTop: primaryScreenTop,
            screens: screenProvider(),
            mouseLocation: NSEvent.mouseLocation
        )
        guard let resolution else {
            coordinatorLog.debug("frames: no screen resolution available")
            return nil
        }

        let context = AnchorPlacementContext(
            axAnchorRect: resolution.axAnchorRect,
            primaryScreenTop: primaryScreenTop,
            screenFrame: resolution.screen.screenFrame,
            visibleFrame: resolution.screen.visibleFrame,
            anchorConfidence: snapshot.anchorConfidence,
            preferredSide: .automatic
        )
        return placementPolicy.frames(
            for: context,
            resultContentHeight: resultContentHeight,
            menuContentWidth: menuContentWidth
        )
    }
}
