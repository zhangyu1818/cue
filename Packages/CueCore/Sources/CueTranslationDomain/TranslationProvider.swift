import CueShared
import Foundation

public protocol TranslationProviding: Sendable {
    func translate(_ request: TranslationRequest) async throws -> TranslationOutcome
}
