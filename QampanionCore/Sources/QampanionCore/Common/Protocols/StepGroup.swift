//
//  StepGroup.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Describes a step of a test case.
public protocol StepGroup: Identifiable, Codable, Hashable, Sendable {
    /// Returns the unique identifier of the step.
    var id: UUID { get }
    /// Returns the description of the step.
    var description: String { get }
}
