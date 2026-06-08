import ApplicationServices
import Foundation

public struct AccessibilityAuthorizationState: Equatable, Sendable {
    public enum RecoveryHint: String, Equatable, Sendable {
        case openSettings
        case showPrompt
        case none
    }

    public let isTrusted: Bool
    public let canPrompt: Bool
    public let lastCheckedAt: Date
    public let recoveryHint: RecoveryHint

    public init(isTrusted: Bool, canPrompt: Bool, lastCheckedAt: Date, recoveryHint: RecoveryHint) {
        self.isTrusted = isTrusted
        self.canPrompt = canPrompt
        self.lastCheckedAt = lastCheckedAt
        self.recoveryHint = recoveryHint
    }
}

public struct AXAuthorization: Sendable {
    private let now: @Sendable () -> Date

    public init(now: @escaping @Sendable () -> Date = Date.init) {
        self.now = now
    }

    public func status(prompt: Bool = false) -> AccessibilityAuthorizationState {
        let key = "AXTrustedCheckOptionPrompt"
        let trusted = AXIsProcessTrustedWithOptions([key: prompt] as CFDictionary)

        return AccessibilityAuthorizationState(
            isTrusted: trusted,
            canPrompt: !trusted,
            lastCheckedAt: now(),
            recoveryHint: trusted ? .none : (prompt ? .openSettings : .showPrompt)
        )
    }
}
