//
//  QampanionFlowGraphManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Logging

/// Builds flow graphs of test cases.
public protocol QampanionFlowGraphManaging: Actor, Sendable {
    /// Builds the flow graph of the test case.
    func flowGraph(
        testCaseID: TestCase.ID
    ) async throws(QampanionFlowGraphError) -> FlowGraph
}

/// Describes errors of the flow graph manager.
public enum QampanionFlowGraphError: ServiceError {
    case testCaseNotFound
    case dataStore(QampanionDataStoreError)

    // MARK: Computed Properties

    public var errorMessage: String {
        switch self {
        case .testCaseNotFound:
            localized("FlowGraph.Error.TestCaseNotFound")
        case let .dataStore(error):
            error.errorMessage
        }
    }

    public var underlyingError: Error? {
        switch self {
        case .testCaseNotFound:
            nil
        case let .dataStore(error):
            error
        }
    }
}

final actor QampanionFlowGraphManager: QampanionFlowGraphManaging {
    // MARK: Static Properties

    private static let nodeLimit: Int = 300

    // MARK: Properties

    private let dataStore: QampanionDataStoring
    private let logger: Logger = Logger(QampanionFlowGraphManager.self)

    // MARK: Lifecycle

    init(dataStore: QampanionDataStoring) {
        self.dataStore = dataStore
    }

    // MARK: Functions

    func flowGraph(
        testCaseID: TestCase.ID
    ) async throws(QampanionFlowGraphError) -> FlowGraph {
        let project: Project
        do {
            project = try await dataStore.activeProject
        } catch {
            throw QampanionFlowGraphError.dataStore(error)
        }

        guard let testCase = project.testCases[testCaseID.uuidString] else {
            throw QampanionFlowGraphError.testCaseNotFound
        }

        var nodes: [FlowNode] = []
        var edges: [FlowEdge] = []
        var warnings: [FlowGraphWarning] = []

        appendSteps(
            of: testCase,
            parentID: nil,
            idPrefix: "",
            path: [testCaseID],
            project: project,
            nodes: &nodes,
            edges: &edges,
            warnings: &warnings,
        )

        return FlowGraph(
            testCaseID: testCaseID,
            nodes: nodes,
            edges: edges,
            warnings: warnings,
        )
    }
}

// MARK: - Private Methods

private extension QampanionFlowGraphManager {
    func appendSteps(
        of testCase: TestCase,
        parentID: String?,
        idPrefix: String,
        path: [TestCase.ID],
        project: Project,
        nodes: inout [FlowNode],
        edges: inout [FlowEdge],
        warnings: inout [FlowGraphWarning],
    ) {
        var previousID: String?

        for step in testCase.steps {
            guard nodes.count < Self.nodeLimit else {
                appendTruncationWarning(to: &warnings)
                return
            }

            let nodeID: String = idPrefix + step.id.uuidString
            let node: FlowNode

            switch step {
            case let .default(item):
                node = FlowNode(
                    id: nodeID,
                    kind: .defaultStep,
                    parentID: parentID,
                    title: item.description,
                    actionsCount: item.actions.count,
                    stepID: item.id,
                    testCaseID: testCase.id,
                    snapshot: item.snapshot,
                )
            case let .networkRequest(item):
                node = makeNode(nodeID, .networkRequest, parentID, item.description, item.id, testCase.id)
            case let .script(item):
                node = makeNode(nodeID, .script, parentID, item.description, item.id, testCase.id)
            case let .linkedSteps(item):
                node = makeNode(nodeID, .linkedFrame, parentID, item.description, item.id, testCase.id)
                nodes.append(node)
                appendEdge(from: previousID, to: nodeID, edges: &edges)
                previousID = nodeID
                appendLinkedSteps(
                    of: item,
                    nodeID: nodeID,
                    path: path,
                    project: project,
                    nodes: &nodes,
                    edges: &edges,
                    warnings: &warnings,
                )
                continue
            }

            nodes.append(node)
            appendEdge(from: previousID, to: nodeID, edges: &edges)
            previousID = nodeID
        }
    }

    func appendLinkedSteps(
        of linkedStep: LinkedStep,
        nodeID: String,
        path: [TestCase.ID],
        project: Project,
        nodes: inout [FlowNode],
        edges: inout [FlowEdge],
        warnings: inout [FlowGraphWarning],
    ) {
        guard
            let linkedTestCaseID = linkedStep.testCaseID,
            let linkedTestCase = project.testCases[linkedTestCaseID.uuidString]
        else {
            logger.warning("Linked step \(linkedStep.id) has no test case")
            warnings.append(.linkedTestCaseNotFound(linkedStepID: linkedStep.id))
            return
        }

        guard !path.contains(linkedTestCaseID) else {
            logger.warning("Cycle detected at linked step \(linkedStep.id)")
            warnings.append(.cycleDetected(linkedStepID: linkedStep.id, testCaseID: linkedTestCaseID))
            return
        }

        appendSteps(
            of: linkedTestCase,
            parentID: nodeID,
            idPrefix: nodeID + "/",
            path: path + [linkedTestCaseID],
            project: project,
            nodes: &nodes,
            edges: &edges,
            warnings: &warnings,
        )
    }

    func appendTruncationWarning(to warnings: inout [FlowGraphWarning]) {
        let warning: FlowGraphWarning = .graphTruncated(limit: Self.nodeLimit)
        guard !warnings.contains(warning) else { return }
        logger.warning("Flow graph is truncated at \(Self.nodeLimit) nodes")
        warnings.append(warning)
    }

    func appendEdge(from previousID: String?, to nodeID: String, edges: inout [FlowEdge]) {
        guard let previousID else { return }
        edges.append(FlowEdge(from: previousID, to: nodeID))
    }

    func makeNode(
        _ id: String,
        _ kind: FlowNode.Kind,
        _ parentID: String?,
        _ title: String,
        _ stepID: UUID,
        _ testCaseID: UUID,
    ) -> FlowNode {
        FlowNode(
            id: id,
            kind: kind,
            parentID: parentID,
            title: title,
            actionsCount: 0,
            stepID: stepID,
            testCaseID: testCaseID,
            snapshot: nil,
        )
    }
}
