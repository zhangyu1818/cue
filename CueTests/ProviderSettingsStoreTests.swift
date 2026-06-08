@testable import CueAppSupport
import CueShared
import Foundation
import Testing

@MainActor
struct ProviderSettingsStoreTests {
    @Test
    func persistsAndReloadsValues() throws {
        let suiteName = UUID().uuidString
        let userDefaults = try #require(UserDefaults(suiteName: suiteName))
        let keychain = InMemoryKeychainStore()

        let store = ProviderSettingsStore(userDefaults: userDefaults, keychain: keychain)
        store.baseURL = "https://example.com/v1/chat/completions"
        store.apiKey = "secret"
        store.model = "gpt-test"
        store.timeoutSeconds = 15
        store.headersText = "X-Test: one"
        let prompts = [
            PromptPreset(name: "English", template: "Translate to English"),
            PromptPreset(name: "Japanese", template: "Translate to Japanese")
        ]
        store.prompts = prompts

        let reloaded = ProviderSettingsStore(userDefaults: userDefaults, keychain: keychain)

        #expect(reloaded.baseURL == "https://example.com/v1/chat/completions")
        #expect(reloaded.apiKey == "secret")
        #expect(reloaded.model == "gpt-test")
        #expect(reloaded.timeoutSeconds == 15)
        #expect(reloaded.headersText == "X-Test: one")
        #expect(reloaded.prompts == prompts)
    }

    @Test
    func seedsDefaultPromptWhenStorageIsEmpty() throws {
        let suiteName = UUID().uuidString
        let userDefaults = try #require(UserDefaults(suiteName: suiteName))

        let store = ProviderSettingsStore(userDefaults: userDefaults, keychain: InMemoryKeychainStore())

        let seeded = PromptPreset.makeDefault()
        #expect(store.prompts.count == 1)
        #expect(store.prompts.first?.name == seeded.name)
        #expect(store.prompts.first?.template == seeded.template)
    }
}
