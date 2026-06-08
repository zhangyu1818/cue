@testable import CueSelection
import Testing

@Suite("AXRoleClassifier")
struct AXRoleClassifierTests {
    @Test("Collection roles are not textual contexts", arguments: [
        "AXOutline",
        "AXOutlineRow",
        "AXTable",
        "AXList",
        "AXRow",
        "AXColumn",
        "AXCell",
        "AXBrowser",
        "AXGrid"
    ])
    func collectionRolesAreNotTextual(role: String) {
        #expect(!AXRoleClassifier.isTextualContext(forRole: role))
    }

    @Test("Text roles are textual contexts", arguments: [
        "AXTextArea",
        "AXTextField",
        "AXComboBox",
        "AXWebArea",
        "AXStaticText"
    ])
    func textRolesAreTextual(role: String) {
        #expect(AXRoleClassifier.isTextualContext(forRole: role))
    }

    @Test("An unknown role defaults to textual so AX-blind text apps keep their fallback")
    func unknownRoleDefaultsToTextual() {
        #expect(AXRoleClassifier.isTextualContext(forRole: nil))
        #expect(AXRoleClassifier.isTextualContext(forRole: "AXSomeFutureRole"))
    }
}
