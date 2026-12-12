//
//  InstallSkillCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct InstallSkillCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "install-skill",
        abstract: "Install the Qampanion skill for AI agents",
    )

    // MARK: Functions

    func run() async throws {
        let skillManager = QampanionCoreFactory.cli.makeSkillManager()
        let destinationURLs = try await skillManager.installSkill()
        let destinationString = destinationURLs.map(\.path).joined(separator: ", ")

        console.info("Skill installed: \(destinationString)")
    }
}
