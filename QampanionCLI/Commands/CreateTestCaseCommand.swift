//
//  CreateTestCaseCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct CreateTestCaseCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "create-test-case",
        abstract: "Create a new test case in a Qampanion project",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "Name of the new test case")
    var name: String

    @Option(name: .long, help: "Description of the new test case")
    var description: String?

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let url = projectArguments.url
        var project = try await projectManager.load(at: url)

        let testCase = TestCase(
            name: name,
            description: description,
            steps: [],
            parameters: TestCaseParameters(),
            defaultValues: TestCaseDefaultValues(),
            deviceParameters: nil,
        )

        project.testCases[testCase.id.uuidString] = testCase

        try await projectManager.update(project, at: url)

        try console.output(testCase, arguments: jsonArguments) {
            "\(testCase.id) | \(testCase.name) | \(testCase.description ?? "No description")"
        }
    }
}
