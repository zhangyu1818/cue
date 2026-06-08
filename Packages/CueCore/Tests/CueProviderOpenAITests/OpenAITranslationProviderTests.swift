import CueProviderOpenAI
import CueShared
import CueTranslationDomain
import Foundation
import Testing

struct OpenAITranslationProviderTests {
    @Test
    func buildsExpectedRequestAndDecodesResponse() async throws {
        let session = MockURLSession { request in
            #expect(request.httpMethod == "POST")
            #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer secret")
            #expect(request.value(forHTTPHeaderField: "x-extra") == "value")

            let body = try #require(request.httpBody)
            let payload = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            let messages = try #require(payload?["messages"] as? [[String: String]])
            #expect(messages.count == 2)
            #expect(messages.last?["content"] == "Hello")

            let url = try #require(request.url)
            let response = try #require(
                HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)
            )
            let data = Data(#"{"choices":[{"message":{"content":"Bonjour"}}]}"#.utf8)
            return (data, response)
        }
        let provider = OpenAITranslationProvider(session: session)
        let request = makeRequest()

        let outcome = try await provider.translate(request)

        #expect(outcome.translatedText == "Bonjour")
        #expect(outcome.sessionID == request.sessionID)
        #expect(outcome.requestID == request.requestID)
    }

    @Test
    func rejectsInvalidResponseBody() async {
        let session = MockURLSession { request in
            let url = try #require(request.url)
            let response = try #require(
                HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)
            )
            let data = Data(#"{"choices":[]}"#.utf8)
            return (data, response)
        }
        let provider = OpenAITranslationProvider(session: session)

        await #expect(throws: DomainFailure.responseInvalid) {
            try await provider.translate(makeRequest())
        }
    }
}
