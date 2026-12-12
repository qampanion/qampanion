//
//  FlowGraph.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct FlowGraph: Codable, Hashable, Sendable {
    // MARK: Properties

    public let testCaseID: UUID
    // Nodes arrive parents before children
    public let nodes: [FlowNode]
    public let edges: [FlowEdge]
    public let warnings: [FlowGraphWarning]

    // MARK: Lifecycle

    public init(
        testCaseID: UUID,
        nodes: [FlowNode],
        edges: [FlowEdge],
        warnings: [FlowGraphWarning],
    ) {
        self.testCaseID = testCaseID
        self.nodes = nodes
        self.edges = edges
        self.warnings = warnings
    }
}

public struct FlowNode: Identifiable, Codable, Hashable, Sendable {
    // MARK: Nested Types

    /// Describes the kind of a flow node.
    public enum Kind: Codable, Hashable, Sendable {
        case defaultStep
        case networkRequest
        case script
        case linkedFrame
    }

    // MARK: Properties

    public let id: String
    public let kind: Kind
    public let parentID: String?
    public let title: String
    public let actionsCount: Int
    public let stepID: UUID
    public let testCaseID: UUID
    public let snapshot: SnapshotMetadata?

    // MARK: Lifecycle

    public init(
        id: String,
        kind: Kind,
        parentID: String?,
        title: String,
        actionsCount: Int,
        stepID: UUID,
        testCaseID: UUID,
        snapshot: SnapshotMetadata?,
    ) {
        self.id = id
        self.kind = kind
        self.parentID = parentID
        self.title = title
        self.actionsCount = actionsCount
        self.stepID = stepID
        self.testCaseID = testCaseID
        self.snapshot = snapshot
    }
}

public struct FlowEdge: Codable, Hashable, Sendable {
    // MARK: Properties

    public let from: String
    public let to: String

    // MARK: Lifecycle

    public init(from: String, to: String) {
        self.from = from
        self.to = to
    }
}

/// Describes a problem found while building a flow graph.
public enum FlowGraphWarning: Codable, Hashable, Sendable {
    case cycleDetected(linkedStepID: UUID, testCaseID: UUID)
    case linkedTestCaseNotFound(linkedStepID: UUID)
    case graphTruncated(limit: Int)
}
