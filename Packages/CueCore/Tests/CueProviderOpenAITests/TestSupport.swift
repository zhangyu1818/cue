import CueProviderOpenAI
import CueShared
import CueTranslationDomain
import Foundation

func makeRequest() -> TranslationRequest {
    TranslationRequest(
        sessionID: SessionID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000001")!),
        requestID: RequestID(rawValue: UUID(uuidString: "00000000-0000-0000-0000-000000000002")!),
        sourceText: "Hello",
        promptTemplate: "Translate this text.",
        providerConfiguration: ProviderConfigurationSnapshot(
            baseURL: URL(string: "https://example.com/v1/chat/completions")!,
            apiKey: "secret",
            model: "gpt-test",
            timeoutSeconds: 15,
            headers: ["x-extra": "value"]
        )
    )
}

struct MockURLSession: URLSessioning {
    let responder: @Sendable (URLRequest) throws -> (Data, URLResponse)

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        try responder(request)
    }
}
