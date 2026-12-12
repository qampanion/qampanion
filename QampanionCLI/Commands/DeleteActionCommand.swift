//
//  DeleteActionCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct DeleteActionCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "delete-action",
        abstract: "Delete an action from a step",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "ID of the test case")
    var testCaseID: UUID

    @Option(name: .long, help: "ID of the step containing the action")
    var stepID: UUID

    @Option(name: .long, help: "ID of the action to delete")
    var actionID: UUID

    // MARK: Functions

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let url = projectArguments.url
        var project = try await projectManager.load(at: url)

        var testCase = try project.testCase(id: testCaseID)

        let (stepIndex, defaultStep) = try testCase.defaultStep(withID: stepID)
        var step = defaultStep
        let actionIndex = try step.actionIndex(of: actionID, in: stepID)

        step.actions.remove(at: actionIndex)
        testCase.steps[stepIndex] = .default(step)
        try await project.save(testCase: testCase, using: projectManager, at: url)

        console.info("Action '\(actionID)' deleted from step '\(stepID)'.")
    }
}
