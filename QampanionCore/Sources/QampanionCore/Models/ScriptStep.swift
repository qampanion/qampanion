//
//  ScriptStep.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// A step that runs a bash script on the host machine during test execution.
public struct ScriptStep: StepGroup {
    // MARK: Properties

    /// The unique identifier of the step.
    public let id: UUID
    /// A human-readable description of the step.
    public var description: String
    /// The bash script content to execute.
    public var script: String
    /// Whether the step is required. If `false`, a failure is ignored and execution continues.
    public var isRequired: Bool

    // MARK: Lifecycle

    /// Creates a script step.
    ///
    /// - Parameters:
    ///   - id: The unique identifier. Defaults to a new `UUID`.
    ///   - description: A human-readable description of the step.
    ///   - script: The bash script content to execute.
    ///   - isRequired: Whether the step is required. Defaults to `true`.
    public init(
        id: UUID = UUID(),
        description: String,
        script: String,
        isRequired: Bool = true,
    ) {
        self.id = id
        self.description = description
        self.script = script
        self.isRequired = isRequired
    }
}

// MARK: - ScriptStep + Duplicating

extension ScriptStep: Duplicating {
    public func duplicated() -> ScriptStep {
        ScriptStep(
            description: description,
            script: script,
            isRequired: isRequired,
        )
    }
}
