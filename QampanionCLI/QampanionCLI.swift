//
//  QampanionCLI.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

@main
struct QampanionCLI: AsyncParsableCommand {
    static var configuration: CommandConfiguration {
        CommandConfiguration(
            commandName: "qampanion",
            abstract: "Qampanion CLI tool",
            version: version,
            subcommands: [
                GetTestCasesCommand.self,
                GetTestCaseCommand.self,
                GetTestPlansCommand.self,
                CreateTestPlanCommand.self,
                UpdateTestPlanCommand.self,
                DeleteTestPlanCommand.self,
                GetDevicesCommand.self,
                GetRuntimesCommand.self,
                CreateDeviceCommand.self,
                InstallRuntimeCommand.self,
                GetTestResultCommand.self,
                RunTestCaseCommand.self,
                RunTestPlanCommand.self,
                CreateProjectCommand.self,
                CreateTestCaseCommand.self,
                CreateStepCommand.self,
                CreateLinkedStepCommand.self,
                CreateActionCommand.self,
                CreateNetworkRequestStepCommand.self,
                CreateComparisonParameterCommand.self,
                CreateScriptStepCommand.self,
                CreateExcludedZoneCommand.self,
                UpdateStepCommand.self,
                DeleteStepCommand.self,
                UpdateActionCommand.self,
                DeleteActionCommand.self,
                UpdateExcludedZoneCommand.self,
                DeleteExcludedZoneCommand.self,
                TakeSnapshotCommand.self,
                GetUIHierarchyCommand.self,
                PerformActionCommand.self,
                LaunchAppCommand.self,
                CheckDependenciesCommand.self,
                InstallDependenciesCommand.self,
                InstallSkillCommand.self,
            ],
        )
    }

    static var version: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.0.0"
    }
}
