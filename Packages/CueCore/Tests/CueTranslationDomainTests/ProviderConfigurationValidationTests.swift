import CueShared
import CueTranslationDomain
import Testing

struct ProviderConfigurationValidationTests {
    @Test
    func rejectsMissingRequiredValues() {
        let validator = ProviderConfigurationValidator()

        let result = validator.validate(ProviderConfigurationDraft())

        guard case let .failure(error) = result else {
            Issue.record("Expected failure, got \(result)")
            return
        }

        #expect(error.issues.contains(.missingBaseURL))
        #expect(error.issues.contains(.missingAPIKey))
        #expect(error.issues.contains(.missingModel))
    }

    @Test
    func normalizesHeaders() {
        let validator = ProviderConfigurationValidator()
        let draft = ProviderConfigurationDraft(
            baseURL: "https://example.com/v1/chat/completions",
            apiKey: "secret",
            model: "gpt-4.1-mini",
            timeoutSeconds: 20,
            headersText: "X-Test: one\nx-test: two\nAnother: value"
        )

        let result = validator.validate(draft)

        guard case let .success(snapshot) = result else {
            Issue.record("Expected success, got \(result)")
            return
        }

        #expect(snapshot.headers["x-test"] == "two")
        #expect(snapshot.headers["another"] == "value")
    }

    @Test(arguments: [0.0, -5.0, Double.infinity, Double.nan])
    func rejectsInvalidTimeout(timeout: Double) {
        let validator = ProviderConfigurationValidator()
        let draft = ProviderConfigurationDraft(
            baseURL: "https://example.com/v1/chat/completions",
            apiKey: "secret",
            model: "gpt-test",
            timeoutSeconds: timeout
        )

        guard case let .failure(error) = validator.validate(draft) else {
            Issue.record("Expected failure for timeout \(timeout)")
            return
        }

        #expect(error.issues.contains(.invalidTimeout))
    }

    @Test(arguments: ["ftp://example.com", "not a url", "://broken"])
    func rejectsInvalidBaseURL(baseURL: String) {
        let validator = ProviderConfigurationValidator()
        let draft = ProviderConfigurationDraft(
            baseURL: baseURL,
            apiKey: "secret",
            model: "gpt-test",
            timeoutSeconds: 30
        )

        guard case let .failure(error) = validator.validate(draft) else {
            Issue.record("Expected failure for baseURL \(baseURL)")
            return
        }

        #expect(error.issues.contains(.invalidBaseURL))
    }

    @Test(arguments: ["MissingColon", " : value", "Key: "])
    func rejectsInvalidHeaders(headersText: String) {
        let validator = ProviderConfigurationValidator()
        let draft = ProviderConfigurationDraft(
            baseURL: "https://example.com/v1/chat/completions",
            apiKey: "secret",
            model: "gpt-test",
            timeoutSeconds: 30,
            headersText: headersText
        )

        guard case let .failure(error) = validator.validate(draft) else {
            Issue.record("Expected failure for headers \(headersText)")
            return
        }

        #expect(error.issues.contains(.invalidHeaders))
    }

    @Test
    func deduplicatesAndSortsIssuesByRawValue() {
        let validator = ProviderConfigurationValidator()
        let draft = ProviderConfigurationDraft(
            baseURL: "ftp://example.com",
            apiKey: "",
            model: "",
            timeoutSeconds: -1
        )

        guard case let .failure(error) = validator.validate(draft) else {
            Issue.record("Expected failure")
            return
        }

        #expect(error.issues == error.issues.sorted(by: { $0.rawValue < $1.rawValue }))
        #expect(Set(error.issues).count == error.issues.count)
        #expect(error.issues.contains(.invalidBaseURL))
        #expect(error.issues.contains(.missingAPIKey))
        #expect(error.issues.contains(.missingModel))
        #expect(error.issues.contains(.invalidTimeout))
    }
}
