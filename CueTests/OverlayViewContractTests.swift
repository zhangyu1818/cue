import CueOverlaySupport
import CueShared
import Testing

@MainActor
struct OverlayViewContractTests {
    @Test
    func menuBuildsFromPresetsWithoutCrashing() {
        let presets = [
            PromptPreset(name: "English", template: "Translate to English"),
            PromptPreset(name: "Chinese", template: "Translate to Chinese")
        ]
        let view = TranslateMenuView(presets: presets) { _ in }

        #expect(view.presets == presets)
    }

    @Test
    func resultViewExposesOnlyCopyActionForResultContent() {
        #expect(TranslationResultView.controlTitles(for: .result("Hello")) == ["Copy"])
        #expect(TranslationResultView.controlTitles(for: .loading).isEmpty)
        #expect(TranslationResultView.controlTitles(for: .failure("Oops")).isEmpty)
    }
}
