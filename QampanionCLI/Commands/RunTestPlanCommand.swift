//
//  RunTestPlanCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct RunTestPlanCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "run-test-plan",
        abstract: "Run a test plan from a Qampanion project",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @OptionGroup
    var bundleArguments: BundleGroupArguments

    @Option(name: .long, help: "ID of the device to run tests on")
    var deviceID: String

    @Option(name: .long, help: "ID of the test plan to run")
    var testPlanID: UUID

    // MARK: Functions

    func run() async throws {
        console.timestamped("Starting ...")

        let factory = QampanionCoreFactory.cli

        let dataStore = factory.makeDataStore()
        let projectManager = factory.makeProjectManager()
        let devicesManager = factory.makeDevicesManager()
        let bundlesManager = factory.makeBundlesManager()
        let testPlansManager = factory.makeTestPlansManager()
        let reportsManager = factory.makeReportsManager()

        console.timestamped("Loading project...")

        let projectURL = projectArguments.url
        let project = try await projectManager.load(at: projectURL)

        console.timestamped("Project '\(project.name)' loaded with \(project.testPlans.count) test plan(s)")

        await dataStore.setActiveProject(project, url: projectURL)

        guard let testPlan = project.testPlans.values.first(where: { $0.id == testPlanID }) else {
            throw CLIError("Test plan '\(testPlanID)' not found.")
        }

        console.timestamped("Loading device '\(deviceID)'...")

        let device = try await devicesManager.device(withID: deviceID)

        await dataStore.setActiveDevice(device)

        console.timestamped("Device '\(device.name)' [\(device.operatingSystem.rawValue)] found")

        let appBundle = try await BundleManager(bundlesManager: bundlesManager, console: console)
            .prepareForTesting(bundleArguments, dataStore: dataStore)

        try appBundle.ensureSupports(device)

        console.timestamped("Running test plan '\(testPlan.name)'...")

        let stream = await testPlansManager.run(
            testPlanID: testPlan.id,
            on: device,
            bundle: appBundle,
            with: project.parameters,
        )

        var runError: Error?
        var finalPlanResult: TestPlanResult?

        do {
            for try await planResult in stream {
                finalPlanResult = planResult

                guard let result = planResult.lastUpdatedResult else { continue }

                let testCaseName = project.testCases[result.testCaseID.uuidString]?.name ?? result.testCaseID.uuidString

                printUpdate(result, testPlanName: testPlan.name, testCaseName: testCaseName)
            }
        } catch {
            runError = error
        }

        try await dataStore.saveProjectIfChanged(project, projectManager: projectManager, console: console)

        if let runError {
            throw runError
        }

        if let finalPlanResult, finalPlanResult.status != .cancelled {
            _ = try await reportsManager.generatePlanReport(testPlanID: testPlan.id)
        }

        if case .failed? = finalPlanResult?.status {
            console.timestamped("Test plan execution completed with failures")
            throw ExitCode.failure
        }

        console.timestamped("Test plan execution completed successfully")
    }
}

private extension RunTestPlanCommand {
    func printUpdate(_ result: TestResult, testPlanName: String, testCaseName: String) {
        switch result.lastUpdateType {
        case .none:
            console.timestamped("[\(testPlanName)] [\(testCaseName)] \(result.status.description)")
        case let .steps(step):
            let status = (result.stepsStatuses[step.id] ?? result.status).description
            console.timestamped("[\(testPlanName)] [\(testCaseName)] Step '\(step.description)': \(status)")
        case let .actions(action, step: step):
            let status = (result.actionsStatuses[action.id] ?? result.status).description
            let prefix =
                "[\(testPlanName)] [\(testCaseName)] Step '\(step.description)' "
                    + "> Action '\(action.combinedDescription)'"
            console.timestamped("\(prefix): \(status)")
        case let .systemEvent(event):
            console.timestamped("[\(testPlanName)] [\(testCaseName)] \(event.debugDescription)")
        case .linkedProgress:
            break
        }
    }
}
