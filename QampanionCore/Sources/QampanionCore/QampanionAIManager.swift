//
//  QampanionAIManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Sends requests to the AI model.
public protocol QampanionAIManaging: Actor, Sendable {
    /// Sends a request to the AI model and returns the decoded answer.
    func complete<Answer: Decodable & Sendable>(
        system: String,
        user: [AIUserPart],
        schema: AIResponseSchema,
        as type: Answer.Type,
    ) async throws -> Answer
}

/// Describes errors of the AI manager.
public enum QampanionAIError: ServiceError {
    case requestFailed(Error)

    // MARK: Computed Properties

    public var errorMessage: String {
        switch self {
        case let .requestFailed(error):
            error.localizedDescription
        }
    }

    public var underlyingError: Error? {
        if case let .requestFailed(error) = self {
            return error
        }
        return nil
    }
}

final actor QampanionAIManager: QampanionAIManaging {
    // MARK: Properties

    private let dataStore: QampanionDataStoring
    private let aiService: AIServicing
    private let aiTokenProvider: AITokenProviding

    // MARK: Lifecycle

    init(dataStore: QampanionDataStoring, aiService: AIServicing, aiTokenProvider: AITokenProviding) {
        self.dataStore = dataStore
        self.aiService = aiService
        self.aiTokenProvider = aiTokenProvider
    }

    // MARK: Functions

    func complete<Answer: Decodable & Sendable>(
        system: String,
        user: [AIUserPart],
        schema: AIResponseSchema,
        as type: Answer.Type,
    ) async throws -> Answer {
        let project = try await dataStore.activeProject
        let parameters = project.parameters
        let connection = AIConnection(
            baseURL: parameters.aiBaseURL,
            token: aiTokenProvider.token(for: project.id),
            model: parameters.aiModel,
        )

        do {
            let completion = try await aiService.complete(
                connection: connection,
                system: system,
                user: user,
                schema: schema,
                as: type,
            )
            return completion.answer
        } catch {
            throw QampanionAIError.requestFailed(error)
        }
    }
}
