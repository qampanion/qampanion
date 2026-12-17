//
//  CreateActionCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct CreateActionCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "create-action",
        abstract: "Create a new action in an existing step",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "ID of the test case")
    var testCaseID: UUID

    @Option(name: .long, help: "ID of the step to add the action to")
    var stepID: UUID

    @Option(name: .long, help: "Description of the new action")
    var description: String

    @OptionGroup
    var actionArguments: ActionGroupArguments

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let url = projectArguments.url
        var project = try await projectManager.load(at: url)

        var testCase = try project.testCase(id: testCaseID)

        let (stepIndex, defaultStep) = try testCase.defaultStep(withID: stepID)
        var step = defaultStep

        let actionType = try actionArguments.makeActionType()

        let action = Action(type: actionType, description: description)

        step.actions.append(action)
        testCase.steps[stepIndex] = .default(step)
        project.testCases[testCaseID.uuidString] = testCase

        try await projectManager.update(project, at: url)

        try console.output(action, arguments: jsonArguments) {
            "\(action.id) | \(action.description) | \(action.type.description)"
        }
    }
}
