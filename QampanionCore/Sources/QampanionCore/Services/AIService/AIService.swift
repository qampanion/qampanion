//
//  AIService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Logging

// MARK: - AIServicing

protocol AIServicing: Sendable {
    func complete<Answer: Decodable & Sendable>(
        connection: AIConnection,
        system: String,
        user: [AIUserPart],
        schema: AIResponseSchema,
        as type: Answer.Type,
    ) async throws(AIServiceError) -> AICompletion<Answer>
}

// MARK: - AIServiceError

enum AIServiceError: ServiceError, Sendable {
    case `internal`(Error)
    case invalidBaseURL
    case missingSettings
    case invalidResponse
    case httpStatus(code: Int, message: String)
    case timeout
    case cancelled
    case emptyAnswer
    case refusal(String)
    case invalidAnswer(Error)

    // MARK: Computed Properties

    var errorMessage: String {
        switch self {
        case let .internal(error):
            error.localizedDescription
        case .invalidBaseURL:
            localized("AI.Error.InvalidBaseURL")
        case .missingSettings:
            localized("AI.Error.MissingSettings")
        case .invalidResponse:
            localized("AI.Error.InvalidResponse")
        case let .httpStatus(code, message):
            localized("AI.Error.HttpStatus_\(code)_\(message)")
        case .timeout:
            localized("AI.Error.Timeout")
        case .cancelled:
            CancellationError().localizedDescription
        case .emptyAnswer:
            localized("AI.Error.EmptyAnswer")
        case let .refusal(reason):
            localized("AI.Error.Refusal_\(reason)")
        case .invalidAnswer:
            localized("AI.Error.InvalidAnswer")
        }
    }

    var underlyingError: Error? {
        switch self {
        case let .internal(error), let .invalidAnswer(error):
            error
        case .cancelled:
            CancellationError()
        default:
            nil
        }
    }
}

// MARK: - AIService

actor AIService: AIServicing {
    // MARK: Properties

    private let requestTimeout: TimeInterval = 120

    private let urlSession: URLSession
    private let directoryProvider: DirectoryProviding
    private let logger: Logger = Logger(AIService.self)

    // MARK: Lifecycle

    init(urlSession: URLSession = .shared, directoryProvider: DirectoryProviding) {
        self.urlSession = urlSession
        self.directoryProvider = directoryProvider
    }

    // MARK: Functions

    func complete<Answer: Decodable & Sendable>(
        connection: AIConnection,
        system: String,
        user: [AIUserPart],
        schema: AIResponseSchema,
        as type: Answer.Type,
    ) async throws(AIServiceError) -> AICompletion<Answer> {
        let model = connection.model.trimmingCharacters(in: .whitespacesAndNewlines)
        let token = connection.token.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseURL = connection.baseURL.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !baseURL.isEmpty, !token.isEmpty, !model.isEmpty else {
            throw .missingSettings
        }

        let url = try makeEndpointURL(from: baseURL)
        let body = try makeBody(model: model, system: system, user: user, schema: schema)

        var request = URLRequest(url: url, timeoutInterval: requestTimeout)
        request.httpMethod = "POST"
        request.httpBody = body
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        logger.info("AI request: \(url.absoluteString), model: \(model), parts: \(user.count), bytes: \(body.count)")

        let (data, response) = try await send(request)
        saveLastResponse(data: data, response: response, model: model, token: token)
        let (content, usage) = try extractContent(from: data, response: response)

        do {
            let answer = try JSONDecoder().decode(Answer.self, from: Data(content.utf8))
            return AICompletion(answer: answer, usage: usage)
        } catch {
            logger.error("AI answer decoding failed: \(error)")
            throw .invalidAnswer(error)
        }
    }
}

// MARK: - Private Methods

private extension AIService {
    func makeEndpointURL(from baseURL: String) throws(AIServiceError) -> URL {
        guard
            let url = URL(string: baseURL),
            let scheme = url.scheme?.lowercased(),
            ["http", "https"].contains(scheme),
            url.host()?.isEmpty == false
        else {
            throw .invalidBaseURL
        }
        return url.appending(path: "chat/completions")
    }

    func makeBody(
        model: String,
        system: String,
        user: [AIUserPart],
        schema: AIResponseSchema,
    ) throws(AIServiceError) -> Data {
        do {
            let parts = try user.map { try AIChatRequest.ContentPart(part: $0) }
            let request = AIChatRequest(
                model: model,
                messages: [.system(system), .user(parts)],
                responseFormat: AIChatRequest.ResponseFormat(
                    jsonSchema: AIChatRequest.JSONSchema(name: schema.name, strict: true, schema: schema.schema)
                ),
            )
            return try JSONEncoder().encode(request)
        } catch {
            throw .internal(error)
        }
    }

    func send(_ request: URLRequest) async throws(AIServiceError) -> (Data, URLResponse) {
        do {
            return try await urlSession.data(for: request)
        } catch let error as URLError where error.code == .timedOut {
            logger.error("AI request timed out")
            throw .timeout
        } catch let error as URLError where error.code == .cancelled {
            throw .cancelled
        } catch is CancellationError {
            throw .cancelled
        } catch {
            logger.error("AI request failed: \(error)")
            throw .internal(error)
        }
    }

    func saveLastResponse(data: Data, response: URLResponse, model: String, token: String) {
        let status = (response as? HTTPURLResponse).map { String($0.statusCode) } ?? "unknown"
        let text =
            String(data: data, encoding: .utf8)
                .map { $0.replacingOccurrences(of: token, with: "***") }
                ?? "<binary body, \(data.count) bytes>"
        let content = """
        date: \(ISO8601DateFormatter().string(from: Date()))
        status: \(status)
        model: \(model)

        \(text)
        """
        let fileURL = directoryProvider.lastAgentResponseLogFileURL

        do {
            try FileManager.default.createDirectory(
                at: fileURL.deletingLastPathComponent(),
                withIntermediateDirectories: true,
            )
            try Data(content.utf8).write(to: fileURL, options: .atomic)
        } catch {
            logger.error("AI response log write failed: \(error.localizedDescription)")
        }
    }

    func extractContent(from data: Data, response: URLResponse) throws(AIServiceError) -> (String, AIUsage?) {
        guard let httpResponse = response as? HTTPURLResponse else {
            throw .invalidResponse
        }

        guard (200..<300).contains(httpResponse.statusCode) else {
            let apiMessage = (try? JSONDecoder().decode(AIErrorResponse.self, from: data))?.error?.message ?? ""
            let message =
                apiMessage.isEmpty
                    ? HTTPURLResponse.localizedString(forStatusCode: httpResponse.statusCode)
                    : apiMessage
            logger.error("AI request failed with status \(httpResponse.statusCode)")
            throw .httpStatus(code: httpResponse.statusCode, message: message)
        }

        guard let completion = try? JSONDecoder().decode(AIChatResponse.self, from: data) else {
            throw .invalidResponse
        }

        let message = completion.choices?.first?.message

        if let refusal = message?.refusal, !refusal.isEmpty {
            throw .refusal(refusal)
        }

        guard let content = message?.content, !content.isEmpty else {
            throw .emptyAnswer
        }

        let usage = completion.usage.map {
            AIUsage(
                promptTokens: $0.promptTokens,
                completionTokens: $0.completionTokens,
                totalTokens: $0.totalTokens,
                cost: $0.cost,
            )
        }

        return (content, usage)
    }
}
