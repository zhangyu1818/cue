import CueShared
import Foundation

public struct TranslationOutcome: Equatable, Sendable {
    public let sessionID: SessionID
    public let requestID: RequestID
    public let translatedText: String

    public init(sessionID: SessionID, requestID: RequestID, translatedText: String) {
        self.sessionID = sessionID
        self.requestID = requestID
        self.translatedText = translatedText
    }
}
