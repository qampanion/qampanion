//
//  GetTestCasesCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct GetTestCasesCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "get-test-cases",
        abstract: "Get list of test cases from a Qampanion project",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let url = projectArguments.url
        let project = try await projectManager.load(at: url)
        let testCases = project.testCases.values.map(TestCase.init(from:))

        try console.output(testCases, arguments: jsonArguments) {
            let data = testCases.map {
                "\($0.id) | \($0.name) | \($0.description ?? "No description")"
            }
            return data.joined(separator: "\n")
        }
    }
}

// MARK: - Private

private extension GetTestCasesCommand {
    struct TestCase: Encodable {
        // MARK: Properties

        let id: UUID
        let name: String
        let description: String?
        let parameters: TestCaseParameters
        let defaultValues: TestCaseDefaultValues
        let deviceParameters: TestCaseDeviceParameters?

        // MARK: Lifecycle

        init(from testCase: QampanionCore.TestCase) {
            self.id = testCase.id
            self.name = testCase.name
            self.description = testCase.description
            self.parameters = testCase.parameters
            self.defaultValues = testCase.defaultValues
            self.deviceParameters = testCase.deviceParameters
        }
    }
}
