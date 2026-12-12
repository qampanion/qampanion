//
//  CreateScriptStepCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct CreateScriptStepCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "create-script-step",
        abstract: "Create a new bash script step in an existing test case",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "ID of the test case to add the step to")
    var testCaseID: UUID

    @Option(name: .long, help: "Description of the new step")
    var description: String

    @Option(name: .long, help: "Bash script content to execute")
    var script: String

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let url = projectArguments.url
        var project = try await projectManager.load(at: url)

        var testCase = try project.testCase(id: testCaseID)

        let step = ScriptStep(
            description: description,
            script: script,
            isRequired: true,
        )

        testCase.steps.append(.script(step))
        try await project.save(testCase: testCase, using: projectManager, at: url)

        try console.output(step, arguments: jsonArguments) {
            "\(step.id) | \(step.description) | SCRIPT"
        }
    }
}
