import CueShared
import CueTranslationDomain
import Foundation
import Testing

@MainActor
struct RegressionCancellationTests {
    @Test(.tags(.regression), .timeLimit(.minutes(1)))
    func lateResponsesAreDroppedAfterDismissal() async {
        let provider = ControllableProvider()
        let controller = SessionController(provider: provider)
        let snapshot = SelectionSnapshot(
            sourceAppPID: 1,
            sourceBundleID: nil,
            capturedAt: Date(),
            selectedText: "Hello",
            selectedRange: TextSelectionRange(location: 0, length: 5),
            anchorRect: .init(x: 0, y: 0, width: 10, height: 10),
            reliability: .reliable
        )

        controller.handle(selectionEvent: .available(snapshot))
        controller.requestTranslation(
            with: ProviderConfigurationDraft(
                baseURL: "https://example.com/v1/chat/completions",
                apiKey: "secret",
                model: "gpt-test",
                timeoutSeconds: 30,
                headersText: ""
            ),
            prompt: "Translate"
        )

        let request = await provider.awaitPendingRequest()
        controller.handle(platformSignal: PlatformSignal(kind: .selectionInvalidated))

        await provider.complete(
            requestID: request.requestID,
            with: TranslationOutcome(
                sessionID: request.sessionID,
                requestID: request.requestID,
                translatedText: "late"
            )
        )
        await Task.yield()
        await Task.yield()

        #expect(controller.state == .hidden)
    }
}
