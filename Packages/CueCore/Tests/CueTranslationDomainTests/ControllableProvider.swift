import CueShared
import CueTranslationDomain
import Foundation

actor ControllableProvider: TranslationProviding {
    struct PendingRequest {
        let sessionID: SessionID
        let requestID: RequestID
        let promptTemplate: String
    }

    private var completions: [RequestID: CheckedContinuation<TranslationOutcome, Error>] = [:]
    private var pending: [PendingRequest] = []
    private var waiters: [CheckedContinuation<PendingRequest, Never>] = []
    private var cancelledCount = 0
    private var cancellationWaiters: [CheckedContinuation<Void, Never>] = []

    func translate(_ request: TranslationRequest) async throws -> TranslationOutcome {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                completions[request.requestID] = continuation
                let entry = PendingRequest(
                    sessionID: request.sessionID,
                    requestID: request.requestID,
                    promptTemplate: request.promptTemplate
                )
                if let waiter = waiters.first {
                    waiters.removeFirst()
                    waiter.resume(returning: entry)
                } else {
                    pending.append(entry)
                }
            }
        } onCancel: {
            Task { await self.cancel(request.requestID) }
        }
    }

    func awaitPendingRequest() async -> PendingRequest {
        if !pending.isEmpty {
            return pending.removeFirst()
        }
        return await withCheckedContinuation { continuation in
            waiters.append(continuation)
        }
    }

    func complete(requestID: RequestID, with outcome: TranslationOutcome) {
        completions.removeValue(forKey: requestID)?.resume(returning: outcome)
    }

    func fail(requestID: RequestID, with error: Error) {
        completions.removeValue(forKey: requestID)?.resume(throwing: error)
    }

    func didCancelAny() async -> Bool {
        if cancelledCount > 0 {
            return true
        }
        await withCheckedContinuation { continuation in
            cancellationWaiters.append(continuation)
        }
        return true
    }

    private func cancel(_ requestID: RequestID) {
        completions.removeValue(forKey: requestID)?.resume(throwing: CancellationError())
        cancelledCount += 1
        let resumed = cancellationWaiters
        cancellationWaiters.removeAll()
        for waiter in resumed {
            waiter.resume()
        }
    }
}
