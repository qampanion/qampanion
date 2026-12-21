//
//  CreateStepCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct CreateStepCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "create-step",
        abstract: "Create a new step in an existing test case",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "ID of the test case to add the step to")
    var testCaseID: UUID

    @Option(name: .long, help: "Description of the new step")
    var description: String

    @Option(name: .long, help: "Snapshot comparison threshold in percent (default: the test case setting)")
    var threshold: Int?

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let url = projectArguments.url
        var project = try await projectManager.load(at: url)

        var testCase = try project.testCase(id: testCaseID)

        let step = Step(
            description: description,
            actions: [],
            excludedZones: testCase.defaultValues.excludedZones,
            snapshot: nil,
            parameters: StepParameters(
                snapshotCompareThreshold: threshold ?? testCase.defaultValues.snapshotThreshold
            ),
        )

        testCase.steps.append(.default(step))
        try await project.save(testCase: testCase, using: projectManager, at: url)

        try console.output(step, arguments: jsonArguments) {
            "\(step.id) | \(step.description)"
        }
    }
}
