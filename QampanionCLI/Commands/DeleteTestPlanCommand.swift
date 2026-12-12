//
//  DeleteTestPlanCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct DeleteTestPlanCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "delete-test-plan",
        abstract: "Delete a test plan from a Qampanion project",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "ID of the test plan to delete")
    var testPlanID: UUID

    // MARK: Functions

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let url = projectArguments.url
        var project = try await projectManager.load(at: url)

        guard project.testPlans[testPlanID.uuidString] != nil else {
            throw CLIError("Test plan '\(testPlanID)' not found.")
        }

        project.testPlans[testPlanID.uuidString] = nil

        try await projectManager.update(project, at: url)

        console.info("Test plan '\(testPlanID)' deleted.")
    }
}
