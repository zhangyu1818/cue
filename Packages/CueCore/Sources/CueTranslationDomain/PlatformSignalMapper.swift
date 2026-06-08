import Foundation

public enum SessionAction: Equatable, Sendable {
    case dismiss(PlatformSignalKind)
}

public struct PlatformSignalMapper: Sendable {
    public init() {}

    public func map(_ signal: PlatformSignal) -> SessionAction {
        .dismiss(signal.kind)
    }
}
