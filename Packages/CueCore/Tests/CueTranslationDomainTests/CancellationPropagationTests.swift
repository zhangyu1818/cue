import CueShared
import CueTranslationDomain
import Foundation
import Testing

@MainActor
struct CancellationPropagationTests {
    @Test(.timeLimit(.minutes(1)))
    func dismissSignalCancelsInFlightRequest() async {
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

        _ = await provider.awaitPendingRequest()
        controller.handle(platformSignal: PlatformSignal(kind: .outsideClick))

        #expect(controller.state == .hidden)
        #expect(await provider.didCancelAny())
    }
}
