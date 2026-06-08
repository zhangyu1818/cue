import CueShared
import CueTranslationDomain
import Testing

struct FailureMessageMapperTests {
    @Test(arguments: [
        (DomainFailure.accessibilityUntrusted, "Cue needs Accessibility permission."),
        (DomainFailure.configurationInvalid([.missingAPIKey]), "Update provider settings to continue."),
        (DomainFailure.authenticationFailed, "Authentication failed."),
        (DomainFailure.rateLimited, "Rate limit reached."),
        (DomainFailure.serviceFailed(statusCode: 500), "The provider couldn't complete this translation."),
        (DomainFailure.transportFailed, "The request couldn't reach the provider."),
        (DomainFailure.timedOut, "The request timed out."),
        (DomainFailure.responseInvalid, "The provider returned an invalid response.")
    ])
    func mapsFailureToMessage(failure: DomainFailure, expected: String) {
        let mapper = FailureMessageMapper()

        #expect(mapper.message(for: failure) == expected)
    }

    @Test(arguments: [
        (SelectionReliability.missingBounds, "This selection can't be anchored here."),
        (SelectionReliability.unsupported, "This selection can't be anchored here."),
        (SelectionReliability.missingText, "This selection can't be read."),
        (SelectionReliability.missingRange, "This selection can't be read."),
        (SelectionReliability.untrusted, "Cue needs Accessibility permission."),
        (SelectionReliability.reliable, "This selection is no longer available.")
    ])
    func mapsSelectionUnavailableToMessage(reliability: SelectionReliability, expected: String) {
        let mapper = FailureMessageMapper()

        #expect(mapper.message(for: .selectionUnavailable(reliability)) == expected)
    }
}
