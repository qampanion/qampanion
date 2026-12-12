//
//  GetTestCaseCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct GetTestCaseCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "get-test-case",
        abstract: "Get detailed information about a specific test case",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "ID of the test case")
    var testCaseID: UUID

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let url = projectArguments.url
        let project = try await projectManager.load(at: url)

        let testCase = try project.testCase(id: testCaseID)

        try console.output(testCase, arguments: jsonArguments) {
            let steps = testCase.steps
                .map { "\($0.id) | \($0.description)" }
                .joined(separator: "\n")
            return [
                "ID: \(testCase.id)",
                "NAME: \(testCase.name)",
                "DESCRIPTION: \(testCase.description ?? "No description")",
                "STEPS:\n\(steps)",
            ].joined(separator: "\n")
        }
    }
}
