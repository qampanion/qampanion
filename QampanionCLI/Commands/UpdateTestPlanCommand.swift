//
//  UpdateTestPlanCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct UpdateTestPlanCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "update-test-plan",
        abstract: "Update a test plan in a Qampanion project",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "ID of the test plan to update")
    var testPlanID: UUID

    @Option(name: .long, help: "New name of the test plan")
    var name: String?

    @Option(name: .long, help: "New description of the test plan")
    var description: String?

    @Option(name: .customLong("test-case-id"), help: "Replace the test cases in the plan. Repeat for each test case")
    var testCaseIDs: [UUID] = []

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    mutating func validate() throws {
        if name == nil, description == nil, testCaseIDs.isEmpty {
            throw ValidationError("Nothing to update. Pass --name, --description, or --test-case-id.")
        }
    }

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let url = projectArguments.url
        var project = try await projectManager.load(at: url)

        guard var testPlan = project.testPlans[testPlanID.uuidString] else {
            throw CLIError("Test plan '\(testPlanID)' not found.")
        }

        let resolvedTestCaseIDs: Set<UUID>?

        if testCaseIDs.isEmpty {
            resolvedTestCaseIDs = nil
        } else {
            resolvedTestCaseIDs = try project.testCaseIDs(matching: testCaseIDs)
        }

        testPlan.update(name: name, description: description, testCaseIDs: resolvedTestCaseIDs)
        project.testPlans[testPlanID.uuidString] = testPlan

        try await projectManager.update(project, at: url)

        try console.output(testPlan, arguments: jsonArguments) {
            "\(testPlan.id) | \(testPlan.name) | \(testPlan.description ?? "No description")"
        }
    }
}
