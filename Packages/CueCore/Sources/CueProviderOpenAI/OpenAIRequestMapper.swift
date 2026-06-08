import CueTranslationDomain
import Foundation

struct OpenAIChatMessage: Encodable {
    let role: String
    let content: String
}

struct OpenAIChatRequest: Encodable {
    let model: String
    let messages: [OpenAIChatMessage]
    let stream: Bool
}

public struct OpenAIRequestMapper: Sendable {
    public init() {}

    public func map(_ request: TranslationRequest) throws -> URLRequest {
        var urlRequest = URLRequest(url: request.providerConfiguration.baseURL)
        urlRequest.httpMethod = "POST"
        urlRequest.timeoutInterval = request.providerConfiguration.timeoutSeconds
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.setValue("Bearer \(request.providerConfiguration.apiKey)", forHTTPHeaderField: "Authorization")

        for (key, value) in request.providerConfiguration.headers {
            urlRequest.setValue(value, forHTTPHeaderField: key)
        }

        let payload = OpenAIChatRequest(
            model: request.providerConfiguration.model,
            messages: [
                OpenAIChatMessage(role: "system", content: request.promptTemplate),
                OpenAIChatMessage(role: "user", content: request.sourceText)
            ],
            stream: false
        )

        urlRequest.httpBody = try JSONEncoder().encode(payload)
        return urlRequest
    }
}
