//
//  CreateTestPlanCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct CreateTestPlanCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "create-test-plan",
        abstract: "Create a new test plan in a Qampanion project",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "Name of the new test plan")
    var name: String

    @Option(name: .long, help: "Description of the new test plan")
    var description: String?

    @Option(name: .customLong("test-case-id"), help: "Test case ID to include. Repeat for each test case")
    var testCaseIDs: [UUID] = []

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    mutating func validate() throws {
        guard !testCaseIDs.isEmpty else {
            throw ValidationError("At least one --test-case-id is required.")
        }
    }

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let url = projectArguments.url
        var project = try await projectManager.load(at: url)

        let testPlan = TestPlan(
            name: name,
            description: description,
            testCaseIDs: try project.testCaseIDs(matching: testCaseIDs),
        )

        project.testPlans[testPlan.id.uuidString] = testPlan

        try await projectManager.update(project, at: url)

        try console.output(testPlan, arguments: jsonArguments) {
            "\(testPlan.id) | \(testPlan.name) | \(testPlan.description ?? "No description")"
        }
    }
}
