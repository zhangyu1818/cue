import Combine
import CueShared
import Foundation
import os
import Security

private let settingsLog = Logger(subsystem: "com.cue", category: "ProviderSettingsStore")

public protocol KeychainStoring: Sendable {
    func string(for account: String) -> String?
    func set(_ value: String, for account: String) throws
    func removeValue(for account: String) throws
}

public struct SystemKeychainStore: KeychainStoring {
    public let service: String

    public init(service: String) {
        self.service = service
    }

    public func string(for account: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else {
            return nil
        }

        return String(data: data, encoding: .utf8)
    }

    public func set(_ value: String, for account: String) throws {
        let data = Data(value.utf8)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let attributes = [kSecValueData as String: data]
        let updateStatus = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if updateStatus == errSecItemNotFound {
            var insertQuery = query
            insertQuery[kSecValueData as String] = data
            let insertStatus = SecItemAdd(insertQuery as CFDictionary, nil)
            guard insertStatus == errSecSuccess else {
                throw Self.keychainError(status: insertStatus, operation: "SecItemAdd")
            }
            return
        }

        guard updateStatus == errSecSuccess else {
            throw Self.keychainError(status: updateStatus, operation: "SecItemUpdate")
        }
    }

    public func removeValue(for account: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw Self.keychainError(status: status, operation: "SecItemDelete")
        }
    }

    private static func keychainError(status: OSStatus, operation: String) -> NSError {
        let message = SecCopyErrorMessageString(status, nil) as String? ?? "Unknown keychain error"
        return NSError(
            domain: NSOSStatusErrorDomain,
            code: Int(status),
            userInfo: [
                NSLocalizedDescriptionKey: "\(operation) failed: \(message)",
                "operation": operation
            ]
        )
    }
}

@MainActor
public final class ProviderSettingsStore: ObservableObject {
    @Published public var baseURL: String {
        didSet { persistIfNeeded() }
    }

    @Published public var apiKey: String {
        didSet { persistIfNeeded() }
    }

    @Published public var model: String {
        didSet { persistIfNeeded() }
    }

    @Published public var timeoutSeconds: Double {
        didSet { persistIfNeeded() }
    }

    @Published public var headersText: String {
        didSet { persistIfNeeded() }
    }

    @Published public var prompts: [PromptPreset] {
        didSet { persistIfNeeded() }
    }

    var draft: ProviderConfigurationDraft {
        ProviderConfigurationDraft(
            baseURL: baseURL,
            apiKey: apiKey,
            model: model,
            timeoutSeconds: timeoutSeconds,
            headersText: headersText
        )
    }

    private let userDefaults: UserDefaults
    private let keychain: any KeychainStoring
    private let apiKeyAccount = "provider.api-key"
    private var isLoading = false

    public init(
        userDefaults: UserDefaults = .standard,
        keychain: any KeychainStoring = SystemKeychainStore(service: "Cue.ProviderSettings")
    ) {
        self.userDefaults = userDefaults
        self.keychain = keychain
        baseURL = ""
        apiKey = ""
        model = ""
        timeoutSeconds = 30
        headersText = ""
        prompts = []
        load()
    }

    public func load() {
        isLoading = true
        baseURL = userDefaults.string(forKey: Keys.baseURL) ?? ""
        model = userDefaults.string(forKey: Keys.model) ?? ""
        headersText = userDefaults.string(forKey: Keys.headersText) ?? ""
        let storedTimeout = userDefaults.object(forKey: Keys.timeoutSeconds) as? Double
        timeoutSeconds = storedTimeout ?? 30
        apiKey = keychain.string(for: apiKeyAccount) ?? ""
        prompts = loadPrompts()
        isLoading = false
    }

    private func loadPrompts() -> [PromptPreset] {
        guard
            let data = userDefaults.data(forKey: Keys.prompts),
            let decoded = try? JSONDecoder().decode([PromptPreset].self, from: data),
            !decoded.isEmpty
        else {
            return [PromptPreset.makeDefault()]
        }

        return decoded
    }

    private func persistIfNeeded() {
        guard !isLoading else {
            return
        }

        userDefaults.set(baseURL, forKey: Keys.baseURL)
        userDefaults.set(model, forKey: Keys.model)
        userDefaults.set(timeoutSeconds, forKey: Keys.timeoutSeconds)
        userDefaults.set(headersText, forKey: Keys.headersText)

        do {
            let data = try JSONEncoder().encode(prompts)
            userDefaults.set(data, forKey: Keys.prompts)
        } catch {
            settingsLog.error("Failed to encode prompts: \(error.localizedDescription, privacy: .public)")
        }

        do {
            if apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                try keychain.removeValue(for: apiKeyAccount)
            } else {
                try keychain.set(apiKey, for: apiKeyAccount)
            }
        } catch {
            settingsLog.error("Failed to persist API key to keychain: \(error.localizedDescription, privacy: .public)")
        }
    }

    private enum Keys {
        static let baseURL = "provider.baseURL"
        static let model = "provider.model"
        static let timeoutSeconds = "provider.timeoutSeconds"
        static let headersText = "provider.headersText"
        static let prompts = "provider.prompts"
    }
}
