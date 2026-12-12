//
//  ProjectPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

protocol ProjectPresenting: Actor, Sendable {
    func loadProject(by url: URL?) async throws(ProjectError) -> ProjectMetadataViewModel
    func loadProjectFromCache() async throws(ProjectError) -> ProjectMetadataViewModel

    func performTestExecution(
        target: ProjectModels.ExecutionTarget?,
        deviceID: DeviceViewModel.ID?,
        deviceAppID: BundleViewModel.ID?,
    ) throws(ProjectError) -> AsyncThrowingStream<ProjectModels.TestResult, Error>
    func performDebugStepTesting(
        testCaseID: TestCaseViewModel.ID?,
        stepID: StepViewModel.ID?,
        deviceID: DeviceViewModel.ID?,
    ) -> AsyncThrowingStream<ProjectModels.TestResult, Error>
    func cancelPerformingTestCaseTesting() async
    func trackReportOpened()

    func performProjectUpdate() async -> AsyncThrowingStream<UpdateProjectResult, Error>
    func performForcedProjectUpdate() async throws(ProjectError)
    func performProjectReload() async throws(ProjectError)

    func shouldShowWelcomeInstruction() async -> Bool
}

actor ProjectPresenter: ProjectPresenting {
    // MARK: Properties

    private let projectProvider: ProjectProviding
    private let testCaseProvider: TestCaseProviding
    private let testPlanProvider: TestPlanProviding
    private let stepProvider: StepProviding
    private let testResultProvider: TestResultProviding
    private let logsProvider: LogsProviding

    private let coreProjectManager: QampanionProjectManaging
    private let coreDevicesManager: QampanionDevicesManaging
    private let coreBundlesManager: QampanionBundlesManaging
    private let coreTestCasesManager: QampanionTestCasesManaging
    private let coreTestPlansManager: QampanionTestPlansManaging
    private let coreReportsManager: QampanionReportsManaging

    private let updateProjectWorker: UpdateProjectWorking
    private let analyticsService: AnalyticsServicing

    @StorageWrapper
    private var recentProjects: Set<RecentProject>

    // MARK: Lifecycle

    init(
        projectProvider: ProjectProviding,
        testCaseProvider: TestCaseProviding,
        testPlanProvider: TestPlanProviding,
        stepProvider: StepProviding,
        testResultProvider: TestResultProviding,
        logsProvider: LogsProviding,
        coreProjectManager: QampanionProjectManaging,
        coreDevicesManager: QampanionDevicesManaging,
        coreBundlesManager: QampanionBundlesManaging,
        coreTestCasesManager: QampanionTestCasesManaging,
        coreTestPlansManager: QampanionTestPlansManaging,
        coreReportsManager: QampanionReportsManaging,
        updateProjectWorker: UpdateProjectWorking,
        analyticsService: AnalyticsServicing,
        recentProjects: StorageWrapper<Set<RecentProject>>,
    ) {
        self.projectProvider = projectProvider
        self.testCaseProvider = testCaseProvider
        self.testPlanProvider = testPlanProvider
        self.stepProvider = stepProvider
        self.testResultProvider = testResultProvider
        self.logsProvider = logsProvider
        self.coreProjectManager = coreProjectManager
        self.coreDevicesManager = coreDevicesManager
        self.coreBundlesManager = coreBundlesManager
        self.coreTestCasesManager = coreTestCasesManager
        self.coreTestPlansManager = coreTestPlansManager
        self.coreReportsManager = coreReportsManager
        self.updateProjectWorker = updateProjectWorker
        self.analyticsService = analyticsService
        self._recentProjects = recentProjects
    }

    // MARK: Functions

    func loadProject(by url: URL?) async throws(ProjectError) -> ProjectMetadataViewModel {
        guard let url else {
            throw ProjectError.invalidProjectURL
        }

        do {
            let project = try await coreProjectManager.load(at: url)
            let projectMetadata = ProjectMetadataViewModel(name: project.name, url: url)
            let recentProject = RecentProject(
                id: project.id,
                title: project.name,
                url: url,
                createdAt: Date(),
            )

            await projectProvider.setActiveProject(project, url: url)
            recentProjects.insert(recentProject)

            return projectMetadata
        } catch {
            throw ProjectError.projectLoadingError(error)
        }
    }

    func loadProjectFromCache() async throws(ProjectError) -> ProjectMetadataViewModel {
        do {
            let project = try await projectProvider.activeProject
            let url = try await projectProvider.activeProjectURL
            return ProjectMetadataViewModel(name: project.name, url: url)
        } catch {
            throw ProjectError.projectLoadingError(error)
        }
    }

    func performTestExecution(
        target: ProjectModels.ExecutionTarget?,
        deviceID: DeviceViewModel.ID?,
        deviceAppID: BundleViewModel.ID?,
    ) throws(ProjectError) -> AsyncThrowingStream<ProjectModels.TestResult, Error> {
        switch target {
        case let .testCase(id):
            performTestCaseTesting(
                testCaseID: id,
                deviceID: deviceID,
                deviceAppID: deviceAppID,
            )
        case let .testPlan(id):
            performTestPlanTesting(
                testPlanID: id,
                deviceID: deviceID,
                deviceAppID: deviceAppID,
            )
        case .none:
            throw ProjectError.testCaseOrPlanRequired
        }
    }

    func performDebugStepTesting(
        testCaseID: TestCaseViewModel.ID?,
        stepID: StepViewModel.ID?,
        deviceID: DeviceViewModel.ID?,
    ) -> AsyncThrowingStream<ProjectModels.TestResult, any Error> {
        AsyncThrowingStream<ProjectModels.TestResult, Error> { continuation in
            guard let testCaseID, let stepID, let deviceID else {
                continuation.finish(throwing: ProjectError.stepRequired)
                return
            }

            Task.detached(priority: .utility) { [weak self] in
                guard let self else { return }

                var testResult = ProjectModels.TestResult(
                    status: .running,
                    isProcessing: true,
                )

                continuation.yield(testResult)

                do {
                    let project = try await projectProvider.activeProject
                    let devices = await coreDevicesManager.loadDevices()

                    guard let device = devices.first(where: { $0.id == deviceID }) else {
                        throw ProjectError.deviceNotFound
                    }

                    analyticsService.track(eventName: .stepDebugLaunched)

                    for try await result in await coreTestCasesManager.debugRun(
                        testCaseID: testCaseID,
                        stepID: stepID,
                        on: device,
                        with: project.parameters,
                    ) {
                        await processLogMessage(by: result)
                        testResult = await mapTestResultStatus(from: result.status, testResult: testResult)
                        continuation.yield(testResult)
                    }
                } catch {
                    await logsProvider.push(
                        .error, message: "Scene.Project.Log.DebugTestStatusError_\(error.localizedDescription)",
                    )
                    continuation.finish(throwing: error)
                    throw error
                }

                continuation.finish()
            }
        }
    }

    func cancelPerformingTestCaseTesting() async {
        await coreTestCasesManager.cancel()
    }

    func trackReportOpened() {
        analyticsService.track(eventName: .reportOpened)
    }

    func performProjectUpdate() async -> AsyncThrowingStream<UpdateProjectResult, Error> {
        await updateProjectWorker.performProjectUpdate()
    }

    func performForcedProjectUpdate() async throws(ProjectError) {
        do {
            try await updateProjectWorker.performForcedProjectUpdate()
        } catch {
            throw ProjectError.projectSavingError(error)
        }
    }

    func performProjectReload() async throws(ProjectError) {
        do {
            try await updateProjectWorker.performProjectReload()
        } catch {
            throw ProjectError.projectReloadingError(error)
        }
    }

    func shouldShowWelcomeInstruction() async -> Bool {
        do {
            let testCases = try await testCaseProvider.loadTestCases()
            return testCases.isEmpty
        } catch {
            return false
        }
    }
}

// MARK: - Private Methods

private extension ProjectPresenter {
    func performTestCaseTesting(
        testCaseID: TestCaseViewModel.ID,
        deviceID: DeviceViewModel.ID?,
        deviceAppID: BundleViewModel.ID?,
    ) -> AsyncThrowingStream<ProjectModels.TestResult, Error> {
        AsyncThrowingStream<ProjectModels.TestResult, Error> { continuation in
            let runID = UUID()

            guard let deviceID else {
                continuation.finish(throwing: ProjectError.deviceNotFound)
                return
            }

            Task.detached(priority: .utility) { [weak self] in
                guard let self else { return }

                var testResult = ProjectModels.TestResult(
                    status: .running,
                    isProcessing: true,
                )

                continuation.yield(testResult)

                do {
                    let project = try await projectProvider.activeProject
                    let devices = await coreDevicesManager.loadDevices()

                    guard let device = devices.first(where: { $0.id == deviceID }) else {
                        throw ProjectError.deviceNotFound
                    }

                    let bundles = await coreBundlesManager.loadList(for: device)
                    let bundle = bundles.first(where: { $0.id == deviceAppID })

                    analyticsService.track(
                        eventName: .testExecutionStarted,
                        additionals: [
                            "run_id": runID.uuidString,
                            "test_type": "testCase",
                            "device_os": device.operatingSystem.rawValue,
                        ],
                    )

                    for try await result in await coreTestCasesManager.run(
                        testCaseID: testCaseID,
                        on: device,
                        bundle: bundle,
                        with: project.parameters,
                    ) {
                        await processLogMessage(by: result)
                        testResult = await mapTestResultStatus(from: result.status, testResult: testResult)
                        continuation.yield(testResult)
                    }

                    analyticsService.track(
                        eventName: .testExecutionCompleted,
                        additionals: [
                            "run_id": runID.uuidString,
                            "test_type": "testCase",
                            "execution_status": testResult.status.rawValue,
                            "device_os": device.operatingSystem.rawValue,
                        ],
                    )

                    if testResult.status == .completed || testResult.status == .failed {
                        testResult.reportURL = await generateReportURL(for: .testCase(testCaseID))
                        continuation.yield(testResult)
                    }
                } catch {
                    await logsProvider.push(
                        .error, message: "Scene.Project.Log.TestStatusError_\(error.localizedDescription)",
                    )

                    let activeDeviceOS = try? await projectProvider.activeDevice.operatingSystem.rawValue

                    analyticsService.track(
                        eventName: .testExecutionCompleted,
                        additionals: [
                            "run_id": runID.uuidString,
                            "test_type": "testCase",
                            "execution_status": testResult.status.rawValue,
                            "device_os": activeDeviceOS ?? "unknown",
                            "failure_reason": error.localizedDescription,
                        ],
                    )

                    continuation.finish(throwing: error)
                    throw error
                }

                continuation.finish()
            }
        }
    }

    func generateReportURL(for target: ProjectModels.ExecutionTarget) async -> URL? {
        do {
            let directoryURL: URL
            switch target {
            case let .testCase(testCaseID):
                directoryURL = try await coreReportsManager.generateReport(testCaseID: testCaseID)
            case let .testPlan(testPlanID):
                directoryURL = try await coreReportsManager.generatePlanReport(testPlanID: testPlanID)
            }
            analyticsService.track(eventName: .reportGenerated)
            return directoryURL
        } catch {
            await logsProvider.push(
                .error, message: "Scene.Project.Log.ReportGenerationError_\(error.localizedDescription)",
            )
            return nil
        }
    }

    func performTestPlanTesting(
        testPlanID: TestPlanViewModel.ID,
        deviceID: DeviceViewModel.ID?,
        deviceAppID: BundleViewModel.ID?,
    ) -> AsyncThrowingStream<ProjectModels.TestResult, Error> {
        AsyncThrowingStream<ProjectModels.TestResult, Error> { continuation in
            let runID = UUID()

            guard let deviceID else {
                continuation.finish(throwing: ProjectError.deviceNotFound)
                return
            }

            Task.detached(priority: .utility) { [weak self] in
                guard let self else { return }

                var testResult = ProjectModels.TestResult(
                    status: .running,
                    isProcessing: true,
                )

                continuation.yield(testResult)

                do {
                    let project = try await projectProvider.activeProject
                    let devices = await coreDevicesManager.loadDevices()

                    guard let device = devices.first(where: { $0.id == deviceID }) else {
                        throw ProjectError.deviceNotFound
                    }

                    let bundles = await coreBundlesManager.loadList(for: device)
                    let bundle = bundles.first(where: { $0.id == deviceAppID })

                    analyticsService.track(
                        eventName: .testExecutionStarted,
                        additionals: [
                            "run_id": runID.uuidString,
                            "test_type": "testPlan",
                            "device_os": device.operatingSystem.rawValue,
                        ],
                    )

                    for try await result in await coreTestPlansManager.run(
                        testPlanID: testPlanID,
                        on: device,
                        bundle: bundle,
                        with: project.parameters,
                    ) {
                        if let lastUpdatedResult = result.lastUpdatedResult {
                            await processLogMessage(by: lastUpdatedResult)
                        }
                        let isSelfHealing =
                            result.status == .running && result.lastUpdatedResult?.status == .selfHealing
                        testResult = await mapTestResultStatus(
                            from: isSelfHealing ? .selfHealing : result.status, testResult: testResult,
                        )
                        continuation.yield(testResult)
                    }

                    analyticsService.track(
                        eventName: .testExecutionCompleted,
                        additionals: [
                            "run_id": runID.uuidString,
                            "test_type": "testPlan",
                            "execution_status": testResult.status.rawValue,
                            "device_os": device.operatingSystem.rawValue,
                        ],
                    )

                    if testResult.status == .completed || testResult.status == .failed {
                        testResult.reportURL = await generateReportURL(for: .testPlan(testPlanID))
                        continuation.yield(testResult)
                    }
                } catch {
                    await logsProvider.push(
                        .error, message: "Scene.Project.Log.TestPlanStatusError_\(error.localizedDescription)",
                    )

                    let activeDeviceOS = try? await projectProvider.activeDevice.operatingSystem.rawValue

                    analyticsService.track(
                        eventName: .testExecutionCompleted,
                        additionals: [
                            "run_id": runID.uuidString,
                            "test_type": "testPlan",
                            "execution_status": testResult.status.rawValue,
                            "device_os": activeDeviceOS ?? "unknown",
                            "failure_reason": error.localizedDescription,
                        ],
                    )

                    continuation.finish(throwing: error)
                    throw error
                }

                continuation.finish()
            }
        }
    }

    func processLogMessage(by result: TestResult) async {
        switch result.lastUpdateType {
        case let .steps(item):
            if let status = result.stepsStatuses[item.id] {
                await logsProvider.push(
                    mapTestStatusToLogLevel(from: status),
                    message: mapTestStatusToLogMessage(from: status, description: item.description),
                )
            }
        case let .actions(action, step):
            if let status = result.actionsStatuses[action.id] {
                await logsProvider.push(
                    mapTestStatusToLogLevel(from: status),
                    message: mapActionStatusToLogMessage(
                        from: status,
                        actionDescription: action.combinedDescription,
                        stepDescription: step.description,
                    ),
                )
            }
        case let .systemEvent(event):
            await logsProvider.push(
                mapSystemEventToLogLevel(from: event),
                message: mapSystemEventToLogMessage(from: event),
            )
        case .none, .linkedProgress:
            break
        }
    }

    func mapTestResultStatus(from status: TestStatus, testResult: ProjectModels.TestResult) async
        -> ProjectModels.TestResult {
        var testResult = testResult

        switch status {
        case .waiting, .running, .skipped:
            testResult.status = .running
            testResult.isProcessing = true
        case .passed:
            testResult.status = .completed
            testResult.isProcessing = false
        case .failed:
            testResult.status = .failed
            testResult.isProcessing = false
        case .cancelled:
            testResult.status = .cancelled
            testResult.isProcessing = false
        case .selfHealing:
            testResult.status = .selfHealing
            testResult.isProcessing = true
        }

        return testResult
    }

    func mapTestStatusToLogLevel(from status: TestStatus) -> LogMessageLevel {
        switch status {
        case .waiting, .running, .selfHealing:
            .info
        case .skipped:
            .warning
        case .passed:
            .info
        case .failed:
            .error
        case .cancelled:
            .warning
        }
    }

    func mapSystemEventToLogLevel(from event: TestResult.SystemEvent) -> LogMessageLevel {
        switch event {
        case .cancelled, .selfHealingFailed, .selfHealingLimitReached: .warning
        default: .info
        }
    }

    func mapTestStatusToLogMessage(from status: TestStatus, description: String) -> LocalizedStringResource {
        switch status {
        case .waiting:
            "Scene.Project.Log.TestStatusWaiting_\(description)"
        case .running:
            "Scene.Project.Log.TestStatusRunning_\(description)"
        case let .skipped(reason):
            "Scene.Project.Log.TestStatusSkipped_\(description)_\(mapFailureReasonToLogMessage(from: reason))"
        case .passed:
            "Scene.Project.Log.TestStatusPassed_\(description)"
        case let .failed(reason):
            "Scene.Project.Log.TestStatusFailed_\(description)_\(mapFailureReasonToLogMessage(from: reason))"
        case .cancelled:
            "Scene.Project.Log.TestStatusCancelled_\(description)"
        case .selfHealing:
            "Scene.Project.Log.TestStatusSelfHealing_\(description)"
        }
    }

    func mapFailureReasonToLogMessage(from reason: TestFailureReason) -> String {
        switch reason {
        case let .internal(message):
            String(localized: "Scene.Project.Log.InternalFailureReason_\(message)")
        case .snapshotMismatch:
            String(localized: "Scene.Project.Log.SnapshotMismatchFailureReason")
        case let .actionExecutionFailed(message):
            String(localized: "Scene.Project.Log.ActionExecutionFailedFailureReason_\(message)")
        case let .networkRequestStatusMismatch(expected, actual):
            String(
                localized: "Scene.Project.Log.NetworkRequestStatusMismatchFailureReason_\(expected.description)_\(actual.description)"
            )
        case let .networkRequestResponseMismatch(key, comparisonType, actual):
            switch comparisonType {
            case let .equal(expected):
                String(
                    localized: "Scene.Project.Log.NetworkRequestResponseMismatchEqualFailureReason_\(key)_\(expected)_\(actual ?? "-")"
                )
            case .exists:
                String(localized: "Scene.Project.Log.NetworkRequestResponseMismatchExistsFailureReason_\(key)")
            default:
                String(localized: "Scene.Project.Log.InternalFailureReason")
            }
        case let .scriptExecutionFailed(message):
            String(localized: "Scene.Project.Log.ScriptExecutionFailedFailureReason_\(message)")
        }
    }

    func mapActionStatusToLogMessage(from status: TestStatus, actionDescription: String, stepDescription: String)
        -> LocalizedStringResource {
        switch status {
        case .waiting:
            "Scene.Project.Log.ActionStatusWaiting_\(actionDescription)_\(stepDescription)"
        case .running:
            "Scene.Project.Log.ActionStatusRunning_\(actionDescription)_\(stepDescription)"
        case let .skipped(reason):
            "Scene.Project.Log.ActionStatusSkipped_\(actionDescription)_\(stepDescription)_\(mapFailureReasonToLogMessage(from: reason))"
        case .passed:
            "Scene.Project.Log.ActionStatusPassed_\(actionDescription)_\(stepDescription)"
        case let .failed(reason):
            "Scene.Project.Log.ActionStatusFailed_\(actionDescription)_\(stepDescription)_\(mapFailureReasonToLogMessage(from: reason))"
        case .cancelled:
            "Scene.Project.Log.ActionStatusCancelled_\(actionDescription)_\(stepDescription)"
        case .selfHealing:
            "Scene.Project.Log.ActionStatusSelfHealing_\(actionDescription)_\(stepDescription)"
        }
    }

    func mapSystemEventToLogMessage(from event: TestResult.SystemEvent) -> LocalizedStringResource {
        switch event {
        case let .bootingDevice(deviceName):
            "Scene.Project.Log.BootingDevice_\(deviceName)"
        case let .deviceBooted(deviceName):
            "Scene.Project.Log.DeviceBooted_\(deviceName)"
        case let .uninstallingApp(bundleName, deviceName):
            "Scene.Project.Log.UninstallingApp_\(bundleName)_\(deviceName)"
        case let .installingApp(bundleName, deviceName):
            "Scene.Project.Log.InstallingApp_\(bundleName)_\(deviceName)"
        case let .appInstalled(bundleName, deviceName):
            "Scene.Project.Log.AppInstalled_\(bundleName)_\(deviceName)"
        case let .launchingApp(bundleName, deviceName):
            "Scene.Project.Log.LaunchingApp_\(bundleName)_\(deviceName)"
        case let .appLaunched(bundleName, deviceName):
            "Scene.Project.Log.AppLaunched_\(bundleName)_\(deviceName)"
        case let .startingTestCase(testCaseName, deviceName):
            "Scene.Project.Log.StartingTestCase_\(testCaseName)_\(deviceName)"
        case let .testCaseExecutionFinished(testCaseName, deviceName):
            "Scene.Project.Log.TestCaseExecutionFinished_\(testCaseName)_\(deviceName)"
        case .cancelled:
            "Scene.Project.Log.CancelledTestCase"
        case let .environmentUpdated(key, value):
            "Scene.Project.Log.EnvironmentUpdated_\(key)_\(value)"
        case let .selfHealingStepSent(stepName):
            "Scene.Project.Log.SelfHealingStepSent_\(stepName)"
        case let .selfHealingVerdict(stepName, verdict, _):
            "Scene.Project.Log.SelfHealingVerdict_\(stepName)_\(mapSelfHealingVerdictToLogMessage(from: verdict))"
        case let .selfHealingFixesApplied(testCaseName):
            "Scene.Project.Log.SelfHealingFixesApplied_\(testCaseName)"
        case let .selfHealingStepSkipped(stepName):
            "Scene.Project.Log.SelfHealingStepSkipped_\(stepName)"
        case let .selfHealingTerminated(stepName):
            "Scene.Project.Log.SelfHealingTerminated_\(stepName)"
        case let .selfHealingFailed(stepName, _):
            "Scene.Project.Log.SelfHealingFailed_\(stepName)"
        case let .selfHealingLimitReached(stepName):
            "Scene.Project.Log.SelfHealingLimitReached_\(stepName)"
        }
    }

    func mapSelfHealingVerdictToLogMessage(from verdict: SelfHealingVerdict) -> String {
        switch verdict {
        case .update:
            String(localized: "Scene.Project.Log.SelfHealingVerdictUpdate")
        case .skip:
            String(localized: "Scene.Project.Log.SelfHealingVerdictSkip")
        case .terminated:
            String(localized: "Scene.Project.Log.SelfHealingVerdictTerminated")
        }
    }
}
