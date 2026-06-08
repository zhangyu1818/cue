@testable import CueAppSupport

final class InMemoryKeychainStore: KeychainStoring, @unchecked Sendable {
    private var values: [String: String] = [:]

    func string(for account: String) -> String? {
        values[account]
    }

    func set(_ value: String, for account: String) throws {
        values[account] = value
    }

    func removeValue(for account: String) throws {
        values.removeValue(forKey: account)
    }
}
