//
//  DeleteExcludedZoneCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct DeleteExcludedZoneCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "delete-excluded-zone",
        abstract: "Delete an excluded zone from a test case",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "ID of the test case")
    var testCaseID: UUID

    @Option(name: .long, help: "ID of the excluded zone to delete")
    var zoneID: UUID

    // MARK: Functions

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let url = projectArguments.url
        var project = try await projectManager.load(at: url)

        var testCase = try project.testCase(id: testCaseID)

        _ = try testCase.updateExcludedZones(withID: zoneID) { zones in
            zones.filter { $0.id != zoneID }
        }

        try await project.save(testCase: testCase, using: projectManager, at: url)

        console.info("Excluded zone '\(zoneID)' deleted from test case '\(testCaseID)'.")
    }
}
