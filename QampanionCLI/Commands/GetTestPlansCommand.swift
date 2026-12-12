//
//  GetTestPlansCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct GetTestPlansCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "get-test-plans",
        abstract: "Get list of test plans from a Qampanion project",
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
        let testPlans = Array(project.testPlans.values)

        try console.output(testPlans, arguments: jsonArguments) {
            let data = testPlans.map {
                "\($0.id) | \($0.name) | \($0.description ?? "No description")"
            }
            return data.joined(separator: "\n")
        }
    }
}
