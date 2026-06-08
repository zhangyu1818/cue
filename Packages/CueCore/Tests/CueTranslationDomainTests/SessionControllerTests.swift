import CueShared
import CueTranslationDomain
import Foundation
import Testing

struct SessionControllerTests {
    @MainActor
    @Test
    func transitionsToMenuForReliableSelection() {
        let controller = SessionController(provider: StubProvider())
        let snapshot = SelectionSnapshot(
            sourceAppPID: 1,
            sourceBundleID: "com.example.app",
            capturedAt: Date(),
            selectedText: "hello",
            selectedRange: TextSelectionRange(location: 0, length: 5),
            anchorRect: .init(x: 10, y: 10, width: 20, height: 20),
            reliability: .reliable
        )

        controller.handle(selectionEvent: .available(snapshot))

        guard case let .menu(presentation) = controller.state else {
            Issue.record("Expected menu state, got \(controller.state)")
            return
        }

        #expect(presentation.selection == snapshot)
    }

    @MainActor
    @Test
    func hidesOnDismissSignal() {
        let controller = SessionController(provider: StubProvider())
        let snapshot = SelectionSnapshot(
            sourceAppPID: 1,
            sourceBundleID: nil,
            capturedAt: Date(),
            selectedText: "hello",
            selectedRange: TextSelectionRange(location: 0, length: 5),
            anchorRect: .init(x: 0, y: 0, width: 10, height: 10),
            reliability: .reliable
        )

        controller.handle(selectionEvent: .available(snapshot))
        controller.handle(platformSignal: PlatformSignal(kind: .outsideClick))

        #expect(controller.state == .hidden)
    }

    @MainActor
    @Test
    func invalidConfigurationTransitionsToFailureWithSettingsMessage() {
        let controller = SessionController(provider: StubProvider())
        controller.handle(selectionEvent: .available(makeReliableSnapshot()))

        controller.requestTranslation(with: ProviderConfigurationDraft(), prompt: "Translate")

        guard case let .failure(_, message) = controller.state else {
            Issue.record("Expected failure state, got \(controller.state)")
            return
        }

        #expect(message == "Update provider settings to continue.")
    }

    @MainActor
    @Test
    func providerDomainFailureTransitionsToFailureWithMappedMessage() async throws {
        let provider = ThrowingProvider(failure: .authenticationFailed)
        let controller = SessionController(provider: provider)
        controller.handle(selectionEvent: .available(makeReliableSnapshot()))

        controller.requestTranslation(with: makeValidDraft(), prompt: "Translate")

        try await waitForFailure(of: controller)

        guard case let .failure(_, message) = controller.state else {
            Issue.record("Expected failure state, got \(controller.state)")
            return
        }

        #expect(message == "Authentication failed.")
    }

    @MainActor
    @Test
    func lateSuccessFromPreviousSessionDoesNotPolluteNewSession() async {
        let provider = ControllableProvider()
        let controller = SessionController(provider: provider)
        let first = makeReliableSnapshot()
        controller.handle(selectionEvent: .available(first))
        controller.requestTranslation(with: makeValidDraft(), prompt: "Translate")

        let firstRequest = await provider.awaitPendingRequest()

        let second = makeReliableSnapshot()
        controller.handle(selectionEvent: .available(second))

        await provider.complete(
            requestID: firstRequest.requestID,
            with: TranslationOutcome(
                sessionID: firstRequest.sessionID,
                requestID: firstRequest.requestID,
                translatedText: "stale"
            )
        )
        await Task.yield()

        guard case let .menu(presentation) = controller.state else {
            Issue.record("Expected menu state for new session, got \(controller.state)")
            return
        }

        #expect(presentation.selection == second)
    }

    @MainActor
    @Test
    func copyableTextReturnsTranslationInResultStateAndNilOtherwise() async throws {
        let provider = ControllableProvider()
        let controller = SessionController(provider: provider)
        controller.handle(selectionEvent: .available(makeReliableSnapshot()))

        #expect(controller.copyableText() == nil)

        controller.requestTranslation(with: makeValidDraft(), prompt: "Translate")
        let request = await provider.awaitPendingRequest()

        #expect(controller.copyableText() == nil)

        await provider.complete(
            requestID: request.requestID,
            with: TranslationOutcome(
                sessionID: request.sessionID,
                requestID: request.requestID,
                translatedText: "Bonjour"
            )
        )
        try await waitForResult(of: controller)

        #expect(controller.copyableText() == "Bonjour")
    }

    @MainActor
    @Test
    func passesProvidedPromptIntoTranslationRequest() async {
        let provider = ControllableProvider()
        let controller = SessionController(provider: provider)
        controller.handle(selectionEvent: .available(makeReliableSnapshot()))

        controller.requestTranslation(with: makeValidDraft(), prompt: "Translate to German")

        let request = await provider.awaitPendingRequest()

        #expect(request.promptTemplate == "Translate to German")
    }
}

@MainActor
private func makeReliableSnapshot() -> SelectionSnapshot {
    SelectionSnapshot(
        sourceAppPID: 1,
        sourceBundleID: "com.example.app",
        capturedAt: Date(),
        selectedText: "hello",
        selectedRange: TextSelectionRange(location: 0, length: 5),
        anchorRect: .init(x: 10, y: 10, width: 20, height: 20),
        reliability: .reliable
    )
}

private func makeValidDraft() -> ProviderConfigurationDraft {
    ProviderConfigurationDraft(
        baseURL: "https://example.com/v1/chat/completions",
        apiKey: "secret",
        model: "gpt-test",
        timeoutSeconds: 30,
        headersText: ""
    )
}

@MainActor
private func waitForFailure(of controller: SessionController) async throws {
    for _ in 0 ..< 100 {
        if case .failure = controller.state {
            return
        }
        await Task.yield()
    }
    Issue.record("Timed out waiting for failure state, got \(controller.state)")
}

@MainActor
private func waitForResult(of controller: SessionController) async throws {
    for _ in 0 ..< 100 {
        if case .result = controller.state {
            return
        }
        await Task.yield()
    }
    Issue.record("Timed out waiting for result state, got \(controller.state)")
}

private struct StubProvider: TranslationProviding {
    func translate(_ request: TranslationRequest) async throws -> TranslationOutcome {
        TranslationOutcome(
            sessionID: request.sessionID,
            requestID: request.requestID,
            translatedText: request.sourceText
        )
    }
}

private struct ThrowingProvider: TranslationProviding {
    let failure: DomainFailure

    func translate(_ request: TranslationRequest) async throws -> TranslationOutcome {
        throw failure
    }
}
