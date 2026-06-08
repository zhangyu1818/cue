import CueShared
import Foundation

public struct TranslationRequest: Equatable, Sendable {
    public let sessionID: SessionID
    public let requestID: RequestID
    public let sourceText: String
    public let promptTemplate: String
    public let providerConfiguration: ProviderConfigurationSnapshot
    public let requestedAt: Date

    public init(
        sessionID: SessionID,
        requestID: RequestID,
        sourceText: String,
        promptTemplate: String,
        providerConfiguration: ProviderConfigurationSnapshot,
        requestedAt: Date = Date()
    ) {
        self.sessionID = sessionID
        self.requestID = requestID
        self.sourceText = sourceText
        self.promptTemplate = promptTemplate
        self.providerConfiguration = providerConfiguration
        self.requestedAt = requestedAt
    }
}
