//
//  BashScriptServicing.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Mockable

@Mockable
/// Runs bash scripts on the host Mac.
public protocol BashScriptServicing: Sendable {
    /// Runs the bash script with the environment values and returns its output.
    func run(
        script: String,
        environments: [ProjectEnvironment],
    ) async throws(BashScriptServiceError) -> String
}

/// Describes errors of the bash script service.
public enum BashScriptServiceError: ServiceError {
    case executionFailed(String)

    // MARK: Computed Properties

    public var errorMessage: String {
        switch self {
        case let .executionFailed(message):
            message
        }
    }

    public var underlyingError: Error? {
        nil
    }
}
