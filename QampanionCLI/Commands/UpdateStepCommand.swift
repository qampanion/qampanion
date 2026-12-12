//
//  UpdateStepCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct UpdateStepCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "update-step",
        abstract: "Update the description, name, or snapshot threshold of an existing step",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "ID of the test case")
    var testCaseID: UUID

    @Option(name: .long, help: "ID of the step to update")
    var stepID: UUID

    @Option(name: .long, help: "New description of the step (not applicable to linked steps)")
    var description: String?

    @Option(name: .long, help: "New name of the linked step (only applicable to linked steps)")
    var name: String?

    @Option(name: .long, help: "New snapshot comparison threshold in percent (only applicable to default steps)")
    var threshold: Int?

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    mutating func validate() throws {
        if description == nil, name == nil, threshold == nil {
            throw ValidationError("Nothing to update. Pass --description, --name, or --threshold.")
        }

        if description != nil, name != nil {
            throw ValidationError("Pass either --description or --name, not both.")
        }

        if name != nil, threshold != nil {
            throw ValidationError("Pass --name alone. --threshold applies only to default steps.")
        }
    }

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let url = projectArguments.url
        var project = try await projectManager.load(at: url)

        var testCase = try project.testCase(id: testCaseID)

        let output = try updateStep(in: &testCase)

        project.testCases[testCaseID.uuidString] = testCase

        try await projectManager.update(project, at: url)

        if jsonArguments.isJSON {
            console.info(try output.jsonString())
        } else if let name = output["name"] {
            console.info("\(output["id"] ?? stepID.uuidString) | \(name)")
        } else {
            console.info("\(output["id"] ?? stepID.uuidString) | \(output["description"] ?? "")")
        }
    }
}

private extension UpdateStepCommand {
    func updateStep(in testCase: inout TestCase) throws -> [String: String] {
        let stepIndex = try testCase.stepIndex(of: stepID)

        switch testCase.steps[stepIndex] {
        case .default(var step):
            guard name == nil else {
                throw CLIError("--name only applies to linked steps. Step '\(stepID)' is a default step.")
            }
            if let description {
                step.description = description
            }
            if let threshold {
                step.parameters.snapshotCompareThreshold = threshold
            }
            testCase.steps[stepIndex] = .default(step)

            var output = ["id": step.id.uuidString, "description": step.description]
            if let threshold {
                output["threshold"] = String(threshold)
            }
            return output
        case .linkedSteps(var linkedStep):
            guard let name else {
                throw CLIError(
                    "--description and --threshold only apply to default, network request, and script steps. "
                        + "Step '\(stepID)' is a linked step."
                )
            }
            linkedStep.description = name
            testCase.steps[stepIndex] = .linkedSteps(linkedStep)
            return ["id": linkedStep.id.uuidString, "name": linkedStep.description]
        case .networkRequest(var networkStep):
            guard let description, threshold == nil else {
                throw CLIError("--name and --threshold do not apply to network request steps.")
            }
            networkStep.description = description
            testCase.steps[stepIndex] = .networkRequest(networkStep)
            return ["id": networkStep.id.uuidString, "description": networkStep.description]
        case .script(var scriptStep):
            guard let description, threshold == nil else {
                throw CLIError("--name and --threshold do not apply to script steps.")
            }
            scriptStep.description = description
            testCase.steps[stepIndex] = .script(scriptStep)
            return ["id": scriptStep.id.uuidString, "description": scriptStep.description]
        }
    }
}
