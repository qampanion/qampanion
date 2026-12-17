//
//  Step.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Alias for `Step` to use more use a more convenient name
public typealias DefaultStep = Step

public struct Step: StepGroup {
    // MARK: Properties

    public let id: UUID
    public var description: String
    public var actions: [Action]
    public var excludedZones: [ExcludedZone]
    public var snapshot: SnapshotMetadata?
    public var parameters: StepParameters

    // MARK: Lifecycle

    public init(
        id: UUID = UUID(),
        description: String,
        actions: [Action],
        excludedZones: [ExcludedZone],
        snapshot: SnapshotMetadata?,
        parameters: StepParameters,
    ) {
        self.id = id
        self.description = description
        self.actions = actions
        self.excludedZones = excludedZones
        self.snapshot = snapshot
        self.parameters = parameters
    }
}

// MARK: - Step + Self-Healing

extension Step {
    /// Returns `true` when an action taps an element. Self-healing keeps the actions of such a step.
    var containsTapElement: Bool {
        actions.contains { $0.type.kind == .tapElement }
    }
}

// MARK: - Step + Duplicating

extension Step: Duplicating {
    public func duplicated() -> Step {
        Step(
            description: description,
            actions: actions.map { $0.duplicated() },
            excludedZones: excludedZones.map { $0.duplicated() },
            snapshot: snapshot,
            parameters: parameters,
        )
    }
}
