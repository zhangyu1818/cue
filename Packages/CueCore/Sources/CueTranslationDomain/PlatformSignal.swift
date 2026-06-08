import Foundation

public enum PlatformSignalKind: String, Equatable, Sendable, Codable, CaseIterable {
    case outsideClick
    case escapePressed
    case sourceAppDeactivated
    case sourceWindowLostFocus
    case selectionInvalidated
    case invalidSettings
}

public struct PlatformSignal: Equatable, Sendable, Codable {
    public let kind: PlatformSignalKind
    public let observedAt: Date

    public init(kind: PlatformSignalKind, observedAt: Date = Date()) {
        self.kind = kind
        self.observedAt = observedAt
    }
}
