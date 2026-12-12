//
//  AITokenProvider.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Mockable

@Mockable
/// Provides the access tokens for the AI model.
public protocol AITokenProviding: Sendable {
    /// Returns the token for the project. A token from the environment overrides the saved one.
    func token(for projectID: UUID) -> String
    /// Returns the token saved for the project.
    func storedToken(for projectID: UUID) -> String
    /// Saves the token for the project.
    func setStoredToken(_ token: String, for projectID: UUID)
}

public struct AITokenProvider: AITokenProviding {
    // MARK: Properties

    @StorageWrapper(.secret("ai.tokens"), value: [:])
    private var tokens: [String: String]

    // MARK: Lifecycle

    public init() {}

    // MARK: Functions

    public func token(for projectID: UUID) -> String {
        if let environmentToken = ProcessInfo.processInfo.environment["QAMPANION_AI_TOKEN"], !environmentToken.isEmpty {
            return environmentToken
        }
        return storedToken(for: projectID)
    }

    public func storedToken(for projectID: UUID) -> String {
        tokens[projectID.uuidString] ?? ""
    }

    public func setStoredToken(_ token: String, for projectID: UUID) {
        var updatedTokens = tokens
        updatedTokens[projectID.uuidString] = token.isEmpty ? nil : token
        tokens = updatedTokens
    }
}
