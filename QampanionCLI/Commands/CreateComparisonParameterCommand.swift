//
//  CreateComparisonParameterCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct CreateComparisonParameterCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "create-comparison-parameter",
        abstract: "Create a new response comparison parameter in an existing network request step",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "ID of the test case")
    var testCaseID: UUID

    @Option(name: .long, help: "ID of the network request step")
    var stepID: UUID

    @Option(name: .long, help: "Human-readable description of the parameter")
    var description: String

    @Option(name: .long, help: "Response key to validate (supports dot-notation for nested keys)")
    var key: String

    @Option(name: .long, help: "Comparison type")
    var comparisonType: ResponseComparisonType.Kind

    @Option(name: .long, help: "Expected value for 'equal' comparison type")
    var expectedValue: String?

    @Option(name: .long, help: "Environment key to save the response value to (optional)")
    var environmentKey: String?

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    mutating func validate() throws {
        if comparisonType == .equal, expectedValue == nil {
            throw ValidationError("--expected-value is required for 'equal' comparison type.")
        }
    }

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let url = projectArguments.url
        var project = try await projectManager.load(at: url)

        var testCase = try project.testCase(id: testCaseID)

        guard let stepIndex = testCase.steps.firstIndex(where: { $0.id == stepID }),
              case .networkRequest(var step) = testCase.steps[stepIndex]
        else {
            throw CLIError("Network request step '\(stepID)' not found in test case '\(testCaseID)'.")
        }

        let parsedComparisonType = ResponseComparisonType(kind: comparisonType, value: expectedValue ?? "")

        let parameter = ResponseComparisonParameter(
            description: description,
            key: key,
            comparisonType: parsedComparisonType,
            environmentKey: environmentKey,
        )

        step.expectedResponseParameters.append(parameter)
        testCase.steps[stepIndex] = .networkRequest(step)
        project.testCases[testCaseID.uuidString] = testCase

        try await projectManager.update(project, at: url)

        try console.output(parameter, arguments: jsonArguments) {
            "\(parameter.id) | \(parameter.key) | \(comparisonType.rawValue)"
        }
    }
}
