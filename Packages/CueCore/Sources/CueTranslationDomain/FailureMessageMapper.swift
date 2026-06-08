import CueShared
import Foundation

public struct FailureMessageMapper: Sendable {
    public init() {}

    public func message(for failure: DomainFailure) -> String {
        switch failure {
        case .accessibilityUntrusted:
            "Cue needs Accessibility permission."
        case let .selectionUnavailable(reliability):
            selectionMessage(for: reliability)
        case .configurationInvalid:
            "Update provider settings to continue."
        case .authenticationFailed, .rateLimited, .serviceFailed, .transportFailed, .timedOut, .responseInvalid:
            providerMessage(for: failure)
        }
    }

    private func selectionMessage(for reliability: SelectionReliability) -> String {
        switch reliability {
        case .missingBounds, .unsupported:
            "This selection can't be anchored here."
        case .missingText, .missingRange:
            "This selection can't be read."
        case .untrusted:
            "Cue needs Accessibility permission."
        case .reliable:
            "This selection is no longer available."
        }
    }

    private func providerMessage(for failure: DomainFailure) -> String {
        switch failure {
        case .authenticationFailed:
            "Authentication failed."
        case .rateLimited:
            "Rate limit reached."
        case .serviceFailed:
            "The provider couldn't complete this translation."
        case .transportFailed:
            "The request couldn't reach the provider."
        case .timedOut:
            "The request timed out."
        case .responseInvalid:
            "The provider returned an invalid response."
        case .accessibilityUntrusted, .selectionUnavailable, .configurationInvalid:
            ""
        }
    }
}
