//
//  CreateProjectCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct CreateProjectCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "create-project",
        abstract: "Create a new Qampanion project",
    )

    // MARK: Properties

    @Option(name: .long, help: "Path to the directory where the project will be created")
    var path: String

    @Option(name: .long, help: "Name of the new project")
    var name: String

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let directoryURL = URL(fileURLWithPath: path)
        let projectURL = directoryURL.appendingPathComponent(name).appendingPathExtension("qpn")

        _ = try await projectManager.create(name, at: projectURL)

        let result = CreateProjectResult(path: projectURL.path)
        try console.output(result, arguments: jsonArguments) {
            projectURL.path
        }
    }
}

private extension CreateProjectCommand {
    struct CreateProjectResult: Codable {
        let path: String
    }
}
