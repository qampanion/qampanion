//
//  RunTestCaseCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct RunTestCaseCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "run-test-case",
        abstract: "Run test cases from a Qampanion project",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @OptionGroup
    var bundleArguments: BundleGroupArguments

    @Option(name: .long, help: "ID of the device to run tests on")
    var deviceID: String

    @Option(name: .long, help: "ID of the test case to run")
    var testCaseID: UUID

    // MARK: Functions

    func run() async throws {
        console.timestamped("Starting ...")

        let factory = QampanionCoreFactory.cli

        let dataStore = factory.makeDataStore()
        let projectManager = factory.makeProjectManager()
        let devicesManager = factory.makeDevicesManager()
        let bundlesManager = factory.makeBundlesManager()
        let testCasesManager = factory.makeTestCasesManager()
        let reportsManager = factory.makeReportsManager()

        console.timestamped("Loading project...")

        let projectURL = projectArguments.url
        let project = try await projectManager.load(at: projectURL)

        console.timestamped("Project '\(project.name)' loaded with \(project.testCases.count) test case(s)")

        await dataStore.setActiveProject(project, url: projectURL)

        let testCase = try project.testCase(id: testCaseID)

        console.timestamped("Loading device '\(deviceID)'...")

        let device = try await devicesManager.device(withID: deviceID)

        await dataStore.setActiveDevice(device)

        console.timestamped("Device '\(device.name)' [\(device.operatingSystem.rawValue)] found")

        let appBundle = try await BundleManager(bundlesManager: bundlesManager, console: console)
            .prepareForTesting(bundleArguments, dataStore: dataStore)

        try appBundle.ensureSupports(device)

        let stream = await testCasesManager.run(
            testCaseID: testCase.id,
            on: device,
            bundle: appBundle,
            with: project.parameters,
        )

        var runError: Error?
        var finalResult: TestResult?

        do {
            for try await result in stream {
                printUpdate(result, testCaseName: testCase.name)
                finalResult = result
            }
        } catch {
            runError = error
        }

        try await dataStore.saveProjectIfChanged(project, projectManager: projectManager, console: console)

        if let runError {
            throw runError
        }

        if let finalResult, finalResult.status != .cancelled {
            _ = try await reportsManager.generateReport(testCaseID: testCase.id)
        }

        if finalResult?.isFailed == true {
            console.timestamped("Test execution completed with failures")
            throw ExitCode.failure
        }

        console.timestamped("Test execution completed successfully")
    }
}

private extension RunTestCaseCommand {
    func printUpdate(_ result: TestResult, testCaseName: String) {
        switch result.lastUpdateType {
        case .none:
            console.timestamped("[\(testCaseName)] \(result.status.description)")
        case let .steps(step):
            let status = (result.stepsStatuses[step.id] ?? result.status).description
            console.timestamped("[\(testCaseName)] Step '\(step.description)': \(status)")
        case let .actions(action, step: step):
            let status = (result.actionsStatuses[action.id] ?? result.status).description
            let prefix = "[\(testCaseName)] Step '\(step.description)' > Action '\(action.combinedDescription)'"
            console.timestamped("\(prefix): \(status)")
        case let .systemEvent(event):
            console.timestamped("[\(testCaseName)] \(event.debugDescription)")
        case .linkedProgress:
            break
        }
    }
}
