import CueShared
import Foundation

@MainActor
public final class SessionController {
    public private(set) var state: SessionState = .hidden {
        didSet {
            onStateChange?(state)
        }
    }

    public var onStateChange: (@MainActor @Sendable (SessionState) -> Void)?

    private let provider: any TranslationProviding
    private let reducer: SessionReducer
    private let signalMapper: PlatformSignalMapper
    private let validator: ProviderConfigurationValidator
    private let failureMessageMapper: FailureMessageMapper
    private var activeRequestID: RequestID?
    private var activeSessionID: SessionID?
    private var task: Task<Void, Never>?

    public init(
        provider: any TranslationProviding,
        reducer: SessionReducer = SessionReducer(),
        signalMapper: PlatformSignalMapper = PlatformSignalMapper(),
        validator: ProviderConfigurationValidator = ProviderConfigurationValidator(),
        failureMessageMapper: FailureMessageMapper = FailureMessageMapper()
    ) {
        self.provider = provider
        self.reducer = reducer
        self.signalMapper = signalMapper
        self.validator = validator
        self.failureMessageMapper = failureMessageMapper
    }

    public func handle(selectionEvent: SelectionEvent) {
        cancelTask()
        let nextState = reducer.state(for: selectionEvent)
        activeRequestID = nil
        activeSessionID = nextState.presentation?.sessionID
        state = nextState
    }

    public func handle(platformSignal: PlatformSignal) {
        switch signalMapper.map(platformSignal) {
        case .dismiss:
            cancelTask()
            activeRequestID = nil
            activeSessionID = nil
            state = reducer.dismissedState()
        }
    }

    public func requestTranslation(with draft: ProviderConfigurationDraft, prompt: String) {
        guard case let .menu(presentation) = state else {
            return
        }

        switch validator.validate(draft) {
        case let .failure(error):
            activeRequestID = nil
            let message = failureMessageMapper.message(for: .configurationInvalid(error.issues))
            state = reducer.failureState(from: .menu(presentation), message: message)
        case let .success(configuration):
            cancelTask()
            let requestID = RequestID()
            let request = TranslationRequest(
                sessionID: presentation.sessionID,
                requestID: requestID,
                sourceText: presentation.selection.selectedText,
                promptTemplate: prompt,
                providerConfiguration: configuration
            )
            activeSessionID = presentation.sessionID
            activeRequestID = requestID
            state = reducer.loadingState(from: .menu(presentation))
            task = Task {
                do {
                    let outcome = try await provider.translate(request)
                    apply(outcome: outcome)
                } catch is CancellationError {
                    handleCancellation(for: requestID, sessionID: presentation.sessionID)
                } catch let failure as DomainFailure {
                    apply(failure: failure, requestID: requestID, sessionID: presentation.sessionID)
                } catch {
                    apply(
                        failure: .transportFailed,
                        requestID: requestID,
                        sessionID: presentation.sessionID
                    )
                }
            }
        }
    }

    public func copyableText() -> String? {
        guard case let .result(_, text) = state else {
            return nil
        }

        return text
    }

    private func cancelTask() {
        task?.cancel()
        task = nil
    }

    private func apply(outcome: TranslationOutcome) {
        guard activeSessionID == outcome.sessionID, activeRequestID == outcome.requestID else {
            return
        }

        activeRequestID = nil
        state = reducer.resultState(from: state, text: outcome.translatedText)
    }

    private func apply(failure: DomainFailure, requestID: RequestID, sessionID: SessionID) {
        guard activeSessionID == sessionID, activeRequestID == requestID else {
            return
        }

        activeRequestID = nil
        state = reducer.failureState(from: state, message: failureMessageMapper.message(for: failure))
    }

    private func handleCancellation(for requestID: RequestID, sessionID: SessionID) {
        guard activeSessionID == sessionID, activeRequestID == requestID else {
            return
        }

        activeRequestID = nil
        activeSessionID = nil
        state = .hidden
    }
}
