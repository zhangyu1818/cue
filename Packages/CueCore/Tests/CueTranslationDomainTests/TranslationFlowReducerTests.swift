import CueShared
import CueTranslationDomain
import Foundation
import Testing

@MainActor
struct TranslationFlowReducerTests {
    @Test(.timeLimit(.minutes(1)))
    func validConfigurationTransitionsFromMenuToResult() async {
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
        #expect(controller.state.isLoading)

        await provider.complete(
            requestID: request.requestID,
            with: TranslationOutcome(
                sessionID: request.sessionID,
                requestID: request.requestID,
                translatedText: "Bonjour"
            )
        )

        for _ in 0 ..< 100 {
            if case .result = controller.state {
                break
            }
            await Task.yield()
        }

        guard case let .result(_, text) = controller.state else {
            Issue.record("Expected result state, got \(controller.state)")
            return
        }

        #expect(text == "Bonjour")
    }
}

private extension SessionState {
    var isLoading: Bool {
        if case .loading = self {
            return true
        }
        return false
    }
}
