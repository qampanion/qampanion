//
//  TakeSnapshotCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct TakeSnapshotCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "take-snapshot",
        abstract: "Take a snapshot from a device and save it into a step",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "ID of the device to take the snapshot from")
    var deviceID: String

    @Option(name: .long, help: "ID of the test case")
    var testCaseID: UUID

    @Option(name: .long, help: "ID of the step to save snapshot into")
    var stepID: UUID

    // MARK: Functions

    func run() async throws {
        let factory = QampanionCoreFactory.cli
        let projectManager = factory.makeProjectManager()
        let snapshotsManager = factory.makeSnapshotsManager()
        let devicesManager = factory.makeDevicesManager()

        let url = projectArguments.url
        var project = try await projectManager.load(at: url)

        var testCase = try project.testCase(id: testCaseID)

        let (stepIndex, defaultStep) = try testCase.defaultStep(withID: stepID)
        var step = defaultStep

        let device = try await devicesManager.device(withID: deviceID)
        try await devicesManager.ensureBooted(device)

        let snapshotData = try await devicesManager.takeSnapshot(from: device)

        step.snapshot = try await snapshotsManager.save(
            snapshotData,
            testCaseID: testCase.id,
            stepID: step.id,
            at: url,
        )
        testCase.steps[stepIndex] = .default(step)
        project.testCases[testCaseID.uuidString] = testCase

        try await projectManager.update(project, at: url)

        console.info("Snapshot saved into step '\(stepID)'.")
    }
}
