import CueShared
import CueTranslationDomain
import Foundation

public protocol URLSessioning: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

extension URLSession: URLSessioning {}

public struct OpenAITranslationProvider: TranslationProviding, Sendable {
    private let session: any URLSessioning
    private let requestMapper: OpenAIRequestMapper
    private let responseDecoder: OpenAIResponseDecoder

    public init(
        session: any URLSessioning = URLSession.shared,
        requestMapper: OpenAIRequestMapper = OpenAIRequestMapper(),
        responseDecoder: OpenAIResponseDecoder = OpenAIResponseDecoder()
    ) {
        self.session = session
        self.requestMapper = requestMapper
        self.responseDecoder = responseDecoder
    }

    public func translate(_ request: TranslationRequest) async throws -> TranslationOutcome {
        let urlRequest = try requestMapper.map(request)

        do {
            let (data, response) = try await session.data(for: urlRequest)
            try mapHTTPFailure(response)
            return try responseDecoder.decode(data, sessionID: request.sessionID, requestID: request.requestID)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError {
            switch error.code {
            case .cancelled:
                throw CancellationError()
            case .timedOut:
                throw DomainFailure.timedOut
            default:
                throw DomainFailure.transportFailed
            }
        } catch let failure as DomainFailure {
            throw failure
        } catch {
            throw DomainFailure.transportFailed
        }
    }

    private func mapHTTPFailure(_ response: URLResponse) throws {
        guard let response = response as? HTTPURLResponse else {
            throw DomainFailure.transportFailed
        }

        switch response.statusCode {
        case 200 ..< 300:
            return
        case 401, 403:
            throw DomainFailure.authenticationFailed
        case 408, 504:
            throw DomainFailure.timedOut
        case 429:
            throw DomainFailure.rateLimited
        default:
            throw DomainFailure.serviceFailed(statusCode: response.statusCode)
        }
    }
}
