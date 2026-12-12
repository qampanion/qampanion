//
//  CreateLinkedStepCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct CreateLinkedStepCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "create-linked-step",
        abstract: "Create a new linked step in an existing test case",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "ID of the test case to add the linked step to")
    var testCaseID: UUID

    @Option(name: .long, help: "Name of the linked step")
    var name: String

    @Option(name: .long, help: "ID of the test case this step links to")
    var linkedTestCaseID: UUID

    @Flag(
        name: .customLong("required"),
        inversion: .prefixedNo,
        help: "Whether the linked step is required (default: true)",
    )
    var isRequired: Bool = true

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let url = projectArguments.url
        var project = try await projectManager.load(at: url)

        var testCase = try project.testCase(id: testCaseID)

        let linkedStep = LinkedStep(
            description: name,
            testCaseID: linkedTestCaseID,
            isRequired: isRequired,
        )

        testCase.steps.append(.linkedSteps(linkedStep))
        try await project.save(testCase: testCase, using: projectManager, at: url)

        try console.output(linkedStep, arguments: jsonArguments) {
            "\(linkedStep.id) | \(linkedStep.description)"
        }
    }
}
