import Foundation

public struct PromptPreset: Identifiable, Equatable, Sendable, Codable {
    public let id: UUID
    public var name: String
    public var template: String

    public init(id: UUID = UUID(), name: String, template: String) {
        self.id = id
        self.name = name
        self.template = template
    }
}

public extension PromptPreset {
    static let defaultTemplate =
        "Translate the text into concise natural language. Return only the translation."

    static func makeDefault() -> PromptPreset {
        PromptPreset(name: "Translate", template: defaultTemplate)
    }
}
