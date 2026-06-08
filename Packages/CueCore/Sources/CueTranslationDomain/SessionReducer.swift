import CueShared
import Foundation

public struct SessionPresentation: Equatable, Sendable {
    public let sessionID: SessionID
    public let selection: SelectionSnapshot

    public init(sessionID: SessionID, selection: SelectionSnapshot) {
        self.sessionID = sessionID
        self.selection = selection
    }
}

public enum SessionState: Equatable, Sendable {
    case hidden
    case menu(SessionPresentation)
    case loading(SessionPresentation)
    case result(SessionPresentation, String)
    case failure(SessionPresentation, String)

    public var presentation: SessionPresentation? {
        switch self {
        case .hidden:
            nil
        case let .menu(presentation),
             let .loading(presentation),
             let .result(presentation, _),
             let .failure(presentation, _):
            presentation
        }
    }
}

public struct SessionReducer: Sendable {
    public init() {}

    public func state(for event: SelectionEvent) -> SessionState {
        switch event {
        case let .available(snapshot) where snapshot.isReliable:
            .menu(SessionPresentation(sessionID: SessionID(), selection: snapshot))
        case .invalidated:
            .hidden
        default:
            .hidden
        }
    }

    public func loadingState(from state: SessionState) -> SessionState {
        guard let presentation = state.presentation else {
            return .hidden
        }

        return .loading(presentation)
    }

    public func resultState(from state: SessionState, text: String) -> SessionState {
        guard let presentation = state.presentation else {
            return .hidden
        }

        return .result(presentation, text)
    }

    public func failureState(from state: SessionState, message: String) -> SessionState {
        guard let presentation = state.presentation else {
            return .hidden
        }

        return .failure(presentation, message)
    }

    public func dismissedState() -> SessionState {
        .hidden
    }
}
