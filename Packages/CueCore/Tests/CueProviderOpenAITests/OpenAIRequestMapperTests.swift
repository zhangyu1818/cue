import CueProviderOpenAI
import CueShared
import CueTranslationDomain
import Foundation
import Testing

struct OpenAIRequestMapperTests {
    private func makeRequest(
        headers: [String: String] = [:],
        timeoutSeconds: Double = 15,
        model: String = "gpt-test",
        baseURL: String = "https://example.com/v1/chat/completions",
        promptTemplate: String = "Translate this text.",
        sourceText: String = "Hello"
    ) -> TranslationRequest {
        TranslationRequest(
            sessionID: SessionID(),
            requestID: RequestID(),
            sourceText: sourceText,
            promptTemplate: promptTemplate,
            providerConfiguration: ProviderConfigurationSnapshot(
                baseURL: URL(string: baseURL)!,
                apiKey: "secret",
                model: model,
                timeoutSeconds: timeoutSeconds,
                headers: headers
            )
        )
    }

    @Test
    func setsBearerAuthorizationAndContentType() throws {
        let mapper = OpenAIRequestMapper()

        let urlRequest = try mapper.map(makeRequest())

        #expect(urlRequest.httpMethod == "POST")
        #expect(urlRequest.value(forHTTPHeaderField: "Authorization") == "Bearer secret")
        #expect(urlRequest.value(forHTTPHeaderField: "Content-Type") == "application/json")
    }

    @Test
    func injectsCustomHeadersPreservingKeyCasing() throws {
        let mapper = OpenAIRequestMapper()

        let urlRequest = try mapper.map(makeRequest(headers: ["X-Org": "team"]))

        #expect(urlRequest.value(forHTTPHeaderField: "X-Org") == "team")
        #expect(urlRequest.value(forHTTPHeaderField: "x-org") == "team")
    }

    @Test
    func userAuthorizationHeaderOverridesBuiltInBearer() throws {
        let mapper = OpenAIRequestMapper()

        let urlRequest = try mapper.map(makeRequest(headers: ["authorization": "Bearer override"]))

        #expect(urlRequest.value(forHTTPHeaderField: "Authorization") == "Bearer override")
    }

    @Test
    func passesModelTimeoutAndBaseURL() throws {
        let mapper = OpenAIRequestMapper()

        let urlRequest = try mapper.map(
            makeRequest(timeoutSeconds: 42, model: "gpt-4.1-mini", baseURL: "https://api.test/v1/chat")
        )

        #expect(urlRequest.timeoutInterval == 42)
        #expect(urlRequest.url == URL(string: "https://api.test/v1/chat"))

        let body = try #require(urlRequest.httpBody)
        let payload = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(payload["model"] as? String == "gpt-4.1-mini")
    }

    @Test
    func encodesStreamFalseAndOrderedMessages() throws {
        let mapper = OpenAIRequestMapper()

        let urlRequest = try mapper.map(
            makeRequest(promptTemplate: "system prompt", sourceText: "source body")
        )

        let body = try #require(urlRequest.httpBody)
        let payload = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(payload["stream"] as? Bool == false)

        let messages = try #require(payload["messages"] as? [[String: String]])
        #expect(messages.count == 2)
        #expect(messages.first?["role"] == "system")
        #expect(messages.first?["content"] == "system prompt")
        #expect(messages.last?["role"] == "user")
        #expect(messages.last?["content"] == "source body")
    }
}
