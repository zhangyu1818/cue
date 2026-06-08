import CueShared
import Foundation

public struct ProviderConfigurationValidator: Sendable {
    public init() {}

    public func validate(
        _ draft: ProviderConfigurationDraft
    ) -> Result<ProviderConfigurationSnapshot, ProviderConfigurationValidationError> {
        var issues: [ProviderConfigurationIssue] = []
        let baseURLString = draft.baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let apiKey = draft.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let model = draft.model.trimmingCharacters(in: .whitespacesAndNewlines)

        if baseURLString.isEmpty {
            issues.append(.missingBaseURL)
        }

        if apiKey.isEmpty {
            issues.append(.missingAPIKey)
        }

        if model.isEmpty {
            issues.append(.missingModel)
        }

        if !draft.timeoutSeconds.isFinite || draft.timeoutSeconds <= 0 {
            issues.append(.invalidTimeout)
        }

        let url = URL(string: baseURLString)
        if !baseURLString.isEmpty, let url {
            if url.scheme?.lowercased() != "https", url.scheme?.lowercased() != "http" {
                issues.append(.invalidBaseURL)
            }
        } else if !baseURLString.isEmpty {
            issues.append(.invalidBaseURL)
        }

        let headersResult = parseHeaders(draft.headersText)
        switch headersResult {
        case let .success(headers):
            guard issues.isEmpty, let url else {
                return failure(issues)
            }

            return .success(
                ProviderConfigurationSnapshot(
                    baseURL: url,
                    apiKey: apiKey,
                    model: model,
                    timeoutSeconds: draft.timeoutSeconds,
                    headers: headers
                )
            )
        case .failure:
            issues.append(.invalidHeaders)
            return failure(issues)
        }
    }

    public func parseHeaders(_ raw: String) -> Result<[String: String], ProviderConfigurationIssue> {
        var headers: [String: String] = [:]
        let lines = raw.split(whereSeparator: \.isNewline)

        for line in lines {
            let entry = String(line).trimmingCharacters(in: .whitespacesAndNewlines)
            if entry.isEmpty {
                continue
            }

            let parts = entry.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2 else {
                return .failure(.invalidHeaders)
            }

            let key = parts[0].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let value = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty, !value.isEmpty else {
                return .failure(.invalidHeaders)
            }
            headers[key] = value
        }

        return .success(headers)
    }

    private func failure(
        _ issues: [ProviderConfigurationIssue]
    ) -> Result<ProviderConfigurationSnapshot, ProviderConfigurationValidationError> {
        let deduplicated = Array(Set(issues)).sorted(by: { $0.rawValue < $1.rawValue })
        return .failure(ProviderConfigurationValidationError(issues: deduplicated))
    }
}
