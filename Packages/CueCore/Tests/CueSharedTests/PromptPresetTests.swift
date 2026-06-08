import CueShared
import Foundation
import Testing

@Suite("PromptPreset")
struct PromptPresetTests {
    @Test("Codable round-trip preserves id, name, and template")
    func codableRoundTrip() throws {
        let preset = try PromptPreset(
            id: #require(UUID(uuidString: "11111111-2222-3333-4444-555555555555")),
            name: "翻译英语",
            template: "Translate into English."
        )

        let data = try JSONEncoder().encode(preset)
        let decoded = try JSONDecoder().decode(PromptPreset.self, from: data)

        #expect(decoded == preset)
    }

    @Test("Array of presets survives Codable round-trip in order")
    func codableArrayRoundTrip() throws {
        let presets = [
            PromptPreset(name: "翻译英语", template: "to English"),
            PromptPreset(name: "翻译中文", template: "to Chinese"),
            PromptPreset(name: "技术词汇", template: "technical terms")
        ]

        let data = try JSONEncoder().encode(presets)
        let decoded = try JSONDecoder().decode([PromptPreset].self, from: data)

        #expect(decoded == presets)
    }

    @Test("Default preset uses the shared default template")
    func makeDefault() {
        let preset = PromptPreset.makeDefault()

        #expect(preset.name == "Translate")
        #expect(preset.template == PromptPreset.defaultTemplate)
    }
}
