import Foundation

public enum DomainFailure: Error, Equatable, Sendable {
    case accessibilityUntrusted
    case selectionUnavailable(SelectionReliability)
    case configurationInvalid([ProviderConfigurationIssue])
    case authenticationFailed
    case rateLimited
    case serviceFailed(statusCode: Int?)
    case transportFailed
    case timedOut
    case responseInvalid
}
