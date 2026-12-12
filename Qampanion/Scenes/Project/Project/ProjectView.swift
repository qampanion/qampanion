//
//  ProjectView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct ProjectView: View {
    // MARK: SwiftUI Properties

    @State
    private var state: ViewState<ProjectMetadataViewModel> = .loading

    @State
    private var devices: [DeviceViewModel] = []
    @State
    private var bundles: [BundleViewModel] = []

    @State
    private var selectedTestCaseID: TestCaseViewModel.ID?
    @State
    private var selectedTestPlanID: TestPlanViewModel.ID?
    @State
    private var selectedStepID: StepSelectionType?
    @State
    private var selectedStepTestCaseID: UUID?
    @State
    private var testCaseViewMode: FlowMapModels.Mode = .list
    @State
    private var canvasTestCaseID: UUID?
    @State
    private var selectedDeviceID: DeviceViewModel.ID?
    @State
    private var selectedBundleID: BundleViewModel.ID?

    @State
    private var isProjectSettingsPresented: Bool = false
    @State
    private var projectSettingsActivePage: SettingsContainerView.Pages = .general
    @State
    private var isProcessing: Bool = false
    @State
    private var processingStatus: ProjectStatusView.Status = .initial
    @State
    private var report: ProjectModels.Report?

    @State
    private var error: Error?
    @State
    private var isShowWelcomeInstruction: Bool = false
    @State
    private var conflictAlert: ProjectModels.ConflictAlert?

    @Environment(\.sendNotification)
    private var sendNotification: SendNotificationAction

    @Environment(\.dismiss)
    private var dismiss

    @Environment(\.openURL)
    private var openURL: OpenURLAction

    @Environment(\.openDirectory)
    private var openDirectory: OpenDirectoryAction

    @Environment(\.scenePhase)
    private var scenePhase

    // MARK: Properties

    let presenter: ProjectPresenting
    let projectURL: URL?

    // MARK: Content Properties

    var body: some View {
        VStack {
            switch state {
            case .loading:
                EmptyView()
            case let .empty(viewModel):
                EmptyStateView(viewModel)
            case let .default(viewModel):
                contentView(viewModel)
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigation) {
                AsyncButton("Scene.Project.LaunchProjectToolbarButton", symbol: .launch) {
                    await handleTestExecutionAction()
                }
                .disabled(isProcessing)
            }

            ToolbarItem(placement: .navigation) {
                AsyncButton("Scene.Project.StopProjectToolbarButton", symbol: .stop) {
                    await requestToStopTestCaseTesting()
                }
                .disabled(!isProcessing)
            }

            ToolbarItem(placement: .status) {
                projectStatusBarView
            }

            if selectedTestCaseID != nil {
                ToolbarItem(placement: .confirmationAction) {
                    testCaseViewModePicker
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                AsyncButton("Scene.Project.OpenIssuesToolbarButton", symbol: .reportIssue) {
                    openURL(Constants.issuesURL)
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                AsyncButton("Scene.Project.OpenProjectSettingsToolbarButton", symbol: .settings) {
                    isProjectSettingsPresented = true
                }
            }
        }
        .task {
            await requestToLoadProject()
            await requestToCheckShouldShowWelcomeInstruction()
            await requestToPerformProjectUpdate()
        }
        .errorAlert(with: $error)
        .conflictResolvingAlert(
            viewModel: $conflictAlert,
            title: "Scene.Project.ConflictAlert.Title",
            description: "Scene.Project.ConflictAlert.Description",
            onReload: { await requestToReloadProject() },
            onSaveAnyway: { await requestToPerformForcedProjectUpdate() },
        )
        .sheet(isPresented: $isProjectSettingsPresented) {
            projectSettingsSheet
        }
        .onReceive(ActionNotificationType.projectWasUpdated.publisher) { _ in
            await requestToRefreshProjectFromCache()
        }
        .onReceive(ActionNotificationType.testCaseWasUpdated.publisher) { _ in
            await requestToCheckShouldShowWelcomeInstruction()
        }
        .onReceive(ActionNotificationType.testCaseWasDeleted.publisher) { _ in
            selectedTestCaseID = nil
            selectedStepID = nil
            await requestToCheckShouldShowWelcomeInstruction()
        }
        .onReceive(ActionNotificationType.testPlanWasDeleted.publisher) { _ in
            selectedTestPlanID = nil
        }
        .onChange(of: selectedTestCaseID) { _, _ in
            selectedStepID = nil
            selectedStepTestCaseID = nil
            testCaseViewMode = .list
        }
        .onChange(of: testCaseViewMode) { _, mode in
            canvasTestCaseID = mode == .canvas ? selectedTestCaseID : nil
            selectedStepID = nil
            selectedStepTestCaseID = nil
        }
        .onReceive(ActionNotificationType.runProjectRequested.publisher) { _ in
            await handleTestExecutionAction()
        }
        .onReceive(ActionNotificationType.stopProjectRequested.publisher) { _ in
            await requestToStopTestCaseTesting()
        }
        .onReceive(ActionNotificationType.openSettingsRequested.publisher) { _ in
            isProjectSettingsPresented = true
        }
        .focusedSceneValue(\.isProjectProcessing, isProcessing)
        .focusedSceneValue(\.isProjectWindowActive, scenePhase == .active)
        .focusedSceneValue(\.closeProjectWindow, requestToCloseProject)
    }
}

// MARK: - Views

private extension ProjectView {
    @ViewBuilder
    func contentView(_ viewModel: ProjectMetadataViewModel) -> some View {
        NavigationSplitView {
            RootListFactory
                .build(
                    with: RootListFactory.Context(
                        selectedTestCaseID: $selectedTestCaseID,
                        selectedTestPlanID: $selectedTestPlanID,
                    )
                )
                .navigationSplitViewColumnWidth(min: 250, ideal: 300, max: 320)
                .id("RootList")
        } detail: {
            VSplitView {
                VStack {
                    if let selectedTestCaseID, testCaseViewMode == .canvas, canvasTestCaseID == selectedTestCaseID {
                        FlowMapFactory
                            .build(
                                with: FlowMapFactory.Context(
                                    testCaseID: selectedTestCaseID,
                                    selectedStepID: $selectedStepID,
                                    selectedStepTestCaseID: $selectedStepTestCaseID,
                                )
                            )
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .id(selectedTestCaseID)
                    } else if let selectedTestCaseID {
                        TestCaseDetailsFactory
                            .build(
                                with: TestCaseDetailsFactory
                                    .Context(
                                        testCaseID: selectedTestCaseID,
                                        selectedStepID: $selectedStepID,
                                        isReportAvailable: isReportAvailable,
                                        onDebugLaunch: { stepID in
                                            await requestToPerformDebugStepTesting(stepID)
                                        },
                                        onOpenReport: {
                                            await requestToOpenReport()
                                        },
                                    )
                            )
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .id(selectedTestCaseID)
                    } else if let selectedTestPlanID {
                        TestPlanDetailsFactory
                            .build(
                                with: TestPlanDetailsFactory.Context(
                                    testPlanID: selectedTestPlanID,
                                    isReportAvailable: isReportAvailable,
                                    onOpenReport: {
                                        await requestToOpenReport()
                                    },
                                )
                            )
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .id(selectedTestPlanID)
                    } else if isShowWelcomeInstruction {
                        WelcomeInstructionFactory.build(with: WelcomeInstructionFactory.Context())
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .id("WelcomeInstruction")
                    } else {
                        EmptyStateView(
                            .empty(
                                with: "Scene.Project.EmptyState.NoTestCaseSelectedTitle",
                                description: "Scene.Project.EmptyState.NoTestCaseSelectedDescription",
                                icon: .image(.emptyStateTestCaseDetails, size: 56),
                            )
                        )
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .transition(.opacity)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                ConsoleFactory.build(with: ConsoleFactory.Context(selectedDeviceID: $selectedDeviceID))
            }
            .frame(minWidth: 450, maxWidth: .infinity)
            .background(Color.background)
        }
        .inspector(isPresented: .constant(true)) {
            stepDetailsView
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.secondaryBackground)
                .interactiveDismissDisabled()
        }
        .inspectorColumnWidth(300)
        .navigationTitle(viewModel.name)
    }

    @ViewBuilder
    var stepDetailsView: some View {
        if let selectedTestCaseID, let selectedStepID {
            let stepTestCaseID: UUID = selectedStepTestCaseID ?? selectedTestCaseID

            switch selectedStepID {
            case let .default(id):
                StepDetailsFactory
                    .build(with: StepDetailsFactory.Context(testCaseID: stepTestCaseID, stepID: id))
                    .id(selectedStepID)
            case let .linked(id):
                LinkedStepDetailsFactory
                    .build(with: LinkedStepDetailsFactory.Context(testCaseID: stepTestCaseID, stepID: id))
                    .id(selectedStepID)
            case let .networkRequest(id):
                NetworkRequestStepDetailsFactory
                    .build(with: NetworkRequestStepDetailsFactory.Context(testCaseID: stepTestCaseID, stepID: id))
                    .id(selectedStepID)
            case let .script(id):
                ScriptStepDetailsFactory
                    .build(with: ScriptStepDetailsFactory.Context(testCaseID: stepTestCaseID, stepID: id))
                    .id(selectedStepID)
            }
        } else {
            EmptyStateView(
                .empty(
                    with: "Scene.Project.EmptyState.NoStepSelectedTitle",
                    description: "Scene.Project.EmptyState.NoStepSelectedDescription",
                    icon: .image(.emptyStateSteps, size: 56),
                )
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.opacity)
        }
    }

    var testCaseViewModePicker: some View {
        Picker("Scene.Project.ViewModeToolbarPicker", selection: $testCaseViewMode) {
            Label("Scene.Project.ViewModeList", systemImage: SFSymbol.flowMapViewList.name)
                .tag(FlowMapModels.Mode.list)
            Label("Scene.Project.ViewModeFlowMap", systemImage: SFSymbol.flowMapViewCanvas.name)
                .tag(FlowMapModels.Mode.canvas)
        }
        .pickerStyle(.segmented)
        .labelStyle(.iconOnly)
        .help("Scene.Project.ViewModeToolbarPicker")
    }

    @ViewBuilder
    var projectStatusBarView: some View {
        ProjectStatusFactory.build(
            with: ProjectStatusFactory.Context(
                selectedDeviceID: $selectedDeviceID,
                selectedBundleID: $selectedBundleID,
                processingStatus: $processingStatus,
            )
        )
        .frame(idealWidth: 400, maxWidth: .infinity)
        .id("ProjectStatus")
    }

    @ViewBuilder
    var projectSettingsSheet: some View {
        SettingsContainerView(
            page: $projectSettingsActivePage,
            onDismiss: {
                projectSettingsActivePage = .general
                isProjectSettingsPresented = false
            },
        )
        .frame(minWidth: 700)
        .frame(height: 450)
        .id("SettingsContainer")
    }
}

// MARK: - Private Methods

private extension ProjectView {
    var selectedExecutionTarget: ProjectModels.ExecutionTarget? {
        if let selectedTestCaseID {
            .testCase(selectedTestCaseID)
        } else if let selectedTestPlanID {
            .testPlan(selectedTestPlanID)
        } else {
            nil
        }
    }

    var selectedReport: ProjectModels.Report? {
        report?.target == selectedExecutionTarget ? report : nil
    }

    var isReportAvailable: Bool {
        !isProcessing && selectedReport != nil
    }

    func handleTestExecutionAction() async {
        if let selectedTestCaseID {
            await requestToPerformTestExecution(for: .testCase(selectedTestCaseID))
        } else if let selectedTestPlanID {
            await requestToPerformTestExecution(for: .testPlan(selectedTestPlanID))
        } else {
            await requestToPerformTestExecution(for: nil)
        }
    }

    func requestToLoadProject() async {
        do {
            let projectViewModel = try await presenter.loadProject(by: projectURL)
            state = .default(projectViewModel)

            if case .default = state {
                sendNotification(.projectWasReloaded)
            }
        } catch {
            state = .empty(error.emptyViewModel)
        }
    }

    func requestToRefreshProjectFromCache() async {
        do {
            let projectViewModel = try await presenter.loadProjectFromCache()
            state = .default(projectViewModel)
        } catch {
            state = .empty(error.emptyViewModel)
        }
    }

    func requestToPerformTestExecution(for target: ProjectModels.ExecutionTarget?) async {
        report = nil
        sendNotification(.testExecutionWasStarted)

        do {
            for try await testResult in try await presenter.performTestExecution(
                target: target,
                deviceID: selectedDeviceID,
                deviceAppID: selectedBundleID,
            ) {
                isProcessing = testResult.isProcessing
                processingStatus = testResult.status

                if let target, let reportURL = testResult.reportURL {
                    report = ProjectModels.Report(target: target, url: reportURL)
                }

                sendNotification(.testExecutionResultWasUpdated)
            }
        } catch ProjectError.testCaseOrPlanRequired {
            self.error = ProjectError.testCaseOrPlanRequired
        } catch {
            isProcessing = false
            processingStatus = .failed
        }

        isProcessing = false
        sendNotification(.testExecutionWasFinished)
    }

    func requestToPerformDebugStepTesting(_ stepID: StepViewModel.ID) async {
        sendNotification(.testExecutionWasStarted)

        do {
            for try await testResult in await presenter.performDebugStepTesting(
                testCaseID: selectedTestCaseID,
                stepID: stepID,
                deviceID: selectedDeviceID,
            ) {
                isProcessing = testResult.isProcessing
                processingStatus = testResult.status
                sendNotification(.testExecutionResultWasUpdated)
            }
        } catch ProjectError.stepRequired {
            self.error = ProjectError.stepRequired
        } catch {
            isProcessing = false
            processingStatus = .failed
        }

        isProcessing = false
        sendNotification(.testExecutionWasFinished)
    }

    func requestToStopTestCaseTesting() async {
        await presenter.cancelPerformingTestCaseTesting()
    }

    func requestToOpenReport() async {
        guard let selectedReport else { return }

        openDirectory(selectedReport.url)
        await presenter.trackReportOpened()
    }

    func requestToPerformProjectUpdate() async {
        guard case .default = state else { return }

        do {
            for try await result in await presenter.performProjectUpdate() {
                switch result {
                case .reloaded:
                    await requestToRefreshProjectFromCache()
                    sendNotification(.projectWasReloaded)
                case .conflict:
                    conflictAlert = ProjectModels.ConflictAlert()
                case .updated:
                    break
                }
            }
        } catch {}
    }

    func requestToReloadProject() async {
        do {
            try await presenter.performProjectReload()
            await requestToRefreshProjectFromCache()
            sendNotification(.projectWasReloaded)
        } catch {
            self.error = error
        }
    }

    func requestToPerformForcedProjectUpdate() async {
        do {
            try await presenter.performForcedProjectUpdate()
        } catch {
            self.error = error
        }
    }

    func requestToCheckShouldShowWelcomeInstruction() async {
        isShowWelcomeInstruction = await presenter.shouldShowWelcomeInstruction()
    }

    func requestToCloseProject() {
        Task {
            await presenter.cancelPerformingTestCaseTesting()
        }
        dismiss()
    }
}
