//
//  DeleteStepCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct DeleteStepCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "delete-step",
        abstract: "Delete a step from a test case",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "ID of the test case")
    var testCaseID: UUID

    @Option(name: .long, help: "ID of the step to delete")
    var stepID: UUID

    // MARK: Functions

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()
        let snapshotsManager = QampanionCoreFactory.cli.makeSnapshotsManager()

        let url = projectArguments.url
        var project = try await projectManager.load(at: url)

        var testCase = try project.testCase(id: testCaseID)

        let stepIndex = try testCase.stepIndex(of: stepID)

        let removedStep = testCase.steps.remove(at: stepIndex)
        project.testCases[testCaseID.uuidString] = testCase

        try await projectManager.update(project, at: url)

        if case let .default(step) = removedStep, step.snapshot != nil {
            do {
                try await snapshotsManager.remove(testCaseID: testCase.id, stepID: step.id, at: url)
            } catch {
                console
                    .error("Warning: snapshot file of step '\(stepID)' was not deleted: \(error.localizedDescription)")
            }
        }

        console.info("Step '\(stepID)' deleted from test case '\(testCaseID)'.")
    }
}
