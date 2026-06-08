import CueShared
import CueTranslationDomain
import Foundation
import Testing

struct SelectionInvalidationTests {
    @MainActor
    @Test
    func invalidationEventHidesVisibleSession() {
        let controller = SessionController(provider: StubInvalidationProvider())
        let snapshot = SelectionSnapshot(
            sourceAppPID: 1,
            sourceBundleID: "com.example.app",
            capturedAt: Date(),
            selectedText: "hello",
            selectedRange: TextSelectionRange(location: 0, length: 5),
            anchorRect: .init(x: 10, y: 10, width: 20, height: 20),
            reliability: .reliable,
            textSource: .axSelectedText,
            anchorSource: .boundsForRange,
            anchorConfidence: .high
        )

        controller.handle(selectionEvent: SelectionEvent.available(snapshot))
        controller.handle(
            selectionEvent: SelectionEvent.invalidated(.selectionCleared)
        )

        #expect(controller.state == SessionState.hidden)
    }
}

private struct StubInvalidationProvider: TranslationProviding {
    func translate(_ request: TranslationRequest) async throws -> TranslationOutcome {
        TranslationOutcome(
            sessionID: request.sessionID,
            requestID: request.requestID,
            translatedText: request.sourceText
        )
    }
}
