import CueShared
import CueTranslationDomain
import Foundation

private struct OpenAIMessage: Decodable {
    let content: String
}

private struct OpenAIChoice: Decodable {
    let message: OpenAIMessage
}

private struct OpenAIChatResponse: Decodable {
    let choices: [OpenAIChoice]
}

public struct OpenAIResponseDecoder: Sendable {
    public init() {}

    public func decode(_ data: Data, sessionID: SessionID, requestID: RequestID) throws -> TranslationOutcome {
        let response = try JSONDecoder().decode(OpenAIChatResponse.self, from: data)
        guard
            let content = response.choices.first?.message.content
            .trimmingCharacters(in: .whitespacesAndNewlines),
            !content.isEmpty
        else {
            throw DomainFailure.responseInvalid
        }

        return TranslationOutcome(sessionID: sessionID, requestID: requestID, translatedText: content)
    }
}
