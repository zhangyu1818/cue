import Foundation

public struct ProviderConfigurationDraft: Equatable, Sendable, Codable {
    public var baseURL: String
    public var apiKey: String
    public var model: String
    public var timeoutSeconds: Double
    public var headersText: String

    public init(
        baseURL: String = "",
        apiKey: String = "",
        model: String = "",
        timeoutSeconds: Double = 30,
        headersText: String = ""
    ) {
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.model = model
        self.timeoutSeconds = timeoutSeconds
        self.headersText = headersText
    }
}

public struct ProviderConfigurationSnapshot: Equatable, Sendable {
    public let baseURL: URL
    public let apiKey: String
    public let model: String
    public let timeoutSeconds: Double
    public let headers: [String: String]

    public init(
        baseURL: URL,
        apiKey: String,
        model: String,
        timeoutSeconds: Double,
        headers: [String: String]
    ) {
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.model = model
        self.timeoutSeconds = timeoutSeconds
        self.headers = headers
    }
}

public enum ProviderConfigurationIssue: String, Error, Equatable, Sendable, Codable, CaseIterable {
    case missingBaseURL
    case invalidBaseURL
    case missingAPIKey
    case missingModel
    case invalidTimeout
    case invalidHeaders
}

public struct ProviderConfigurationValidationError: Error, Equatable, Sendable {
    public let issues: [ProviderConfigurationIssue]

    public init(issues: [ProviderConfigurationIssue]) {
        self.issues = issues
    }
}
