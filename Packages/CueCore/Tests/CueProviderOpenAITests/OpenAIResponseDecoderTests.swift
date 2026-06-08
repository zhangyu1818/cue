import CueProviderOpenAI
import CueShared
import CueTranslationDomain
import Foundation
import Testing

struct OpenAIResponseDecoderTests {
    private let sessionID = SessionID()
    private let requestID = RequestID()

    @Test
    func decodesContentFromFirstChoice() throws {
        let decoder = OpenAIResponseDecoder()
        let data = Data(#"{"choices":[{"message":{"content":"  Bonjour  "}}]}"#.utf8)

        let outcome = try decoder.decode(data, sessionID: sessionID, requestID: requestID)

        #expect(outcome.translatedText == "Bonjour")
        #expect(outcome.sessionID == sessionID)
        #expect(outcome.requestID == requestID)
    }

    @Test
    func rejectsEmptyChoices() {
        let decoder = OpenAIResponseDecoder()
        let data = Data(#"{"choices":[]}"#.utf8)

        #expect(throws: DomainFailure.responseInvalid) {
            try decoder.decode(data, sessionID: sessionID, requestID: requestID)
        }
    }

    @Test
    func rejectsWhitespaceOnlyContent() {
        let decoder = OpenAIResponseDecoder()
        let data = Data(#"{"choices":[{"message":{"content":"   "}}]}"#.utf8)

        #expect(throws: DomainFailure.responseInvalid) {
            try decoder.decode(data, sessionID: sessionID, requestID: requestID)
        }
    }
}
