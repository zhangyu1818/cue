import CueProviderOpenAI
import CueShared
import CueTranslationDomain
import Foundation
import Testing

struct OpenAITransportFailureTests {
    @Test(arguments: [
        (401, DomainFailure.authenticationFailed),
        (403, DomainFailure.authenticationFailed),
        (408, DomainFailure.timedOut),
        (429, DomainFailure.rateLimited),
        (500, DomainFailure.serviceFailed(statusCode: 500)),
        (504, DomainFailure.timedOut)
    ])
    func mapsHTTPStatusToDomainFailure(statusCode: Int, expected: DomainFailure) async {
        let session = MockURLSession { request in
            let url = try #require(request.url)
            let response = try #require(
                HTTPURLResponse(url: url, statusCode: statusCode, httpVersion: nil, headerFields: nil)
            )
            return (Data("{}".utf8), response)
        }
        let provider = OpenAITranslationProvider(session: session)

        await #expect(throws: expected) {
            try await provider.translate(makeRequest())
        }
    }

    @Test
    func mapsNonHTTPResponseToTransportFailure() async {
        let session = MockURLSession { request in
            let url = try #require(request.url)
            let response = URLResponse(url: url, mimeType: nil, expectedContentLength: 0, textEncodingName: nil)
            return (Data("{}".utf8), response)
        }
        let provider = OpenAITranslationProvider(session: session)

        await #expect(throws: DomainFailure.transportFailed) {
            try await provider.translate(makeRequest())
        }
    }

    @Test
    func mapsTimeoutErrors() async {
        let session = MockURLSession { _ in
            throw URLError(.timedOut)
        }
        let provider = OpenAITranslationProvider(session: session)

        await #expect(throws: DomainFailure.timedOut) {
            try await provider.translate(makeRequest())
        }
    }

    @Test
    func mapsURLCancellationToCancellationError() async {
        let session = MockURLSession { _ in
            throw URLError(.cancelled)
        }
        let provider = OpenAITranslationProvider(session: session)

        await #expect(throws: CancellationError.self) {
            try await provider.translate(makeRequest())
        }
    }
}
