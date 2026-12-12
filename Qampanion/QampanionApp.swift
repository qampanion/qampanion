//
//  QampanionApp.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import FirebaseCore
import QampanionCore
import Sparkle
import SwiftUI

@main
struct QampanionApp: App {
    // MARK: SwiftUI Properties

    @Environment(\.openWindow)
    private var openWindow

    @Environment(\.dismissWindow)
    private var dismissWindow

    // MARK: Properties

    private let projectSessionWorker: ProjectSessionWorking

    // MARK: Computed Properties

    var body: some Scene {
        Window("Common.WindowTitle", id: WindowType.welcome.rawValue) {
            WelcomeFactory.build(
                with: WelcomeFactory.Context(completion: { projectURL in
                    dismissWindow(id: WindowType.welcome.rawValue)
                    dismissWindow(id: WindowType.project.rawValue)

                    if let projectURL {
                        openProject(projectURL)
                    }
                })
            )
            .containerBackground(.thinMaterial, for: .window)
            .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        }
        .handlesExternalEvents(matching: [])
        .restorationBehavior(.automatic)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.automatic)
        .windowBackgroundDragBehavior(.enabled)
        .defaultSize(width: 750, height: 500)

        WindowGroup(id: WindowType.project.rawValue, for: URL.self) { $projectURL in
            ProjectFactory.build(with: ProjectFactory.Context(projectURL: projectURL))
        }
        .handlesExternalEvents(matching: [])
        .restorationBehavior(.automatic)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 800, height: 600)
        .commands {
            QampanionContextMenu()
        }

        Window("Common.WindowTitle", id: WindowType.urlHandler.rawValue) {
            Color.clear
                .frame(width: 0, height: 0)
                .onOpenURL { url in
                    dismissWindow(id: WindowType.project.rawValue)
                    dismissWindow(id: WindowType.urlHandler.rawValue)
                    dismissWindow(id: WindowType.welcome.rawValue)

                    openProject(url)
                }
        }
        .handlesExternalEvents(matching: ["*"])
        .restorationBehavior(.disabled)
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultSize(width: 0, height: 0)
    }

    // MARK: Lifecycle

    init() {
        let feedURLString = Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") as? String
        let hasFeedURL = feedURLString?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
        let sparkleUpdater = hasFeedURL
            ? SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
            : nil

        let qampanionDataStore = QampanionCoreFactory.default.makeDataStore()
        let qampanionProjectManager = QampanionCoreFactory.default.makeProjectManager()
        let qampanionSnapshotsManager = QampanionCoreFactory.default.makeSnapshotsManager()
        let qampanionDevicesManager = QampanionCoreFactory.default.makeDevicesManager()
        let qampanionRuntimesManager = QampanionCoreFactory.default.makeRuntimesManager()
        let qampanionBundlesManager = QampanionCoreFactory.default.makeBundlesManager()
        let qampanionTestCasesManager = QampanionCoreFactory.default.makeTestCasesManager()
        let qampanionTestPlansManager = QampanionCoreFactory.default.makeTestPlansManager()
        let qampanionFlowGraphManager = QampanionCoreFactory.default.makeFlowGraphManager()
        let qampanionReportsManager = QampanionCoreFactory.default.makeReportsManager()
        let qampanionSystemUtilitiesManager = QampanionCoreFactory.default.makeSystemUtilitiesManager()
        let qampanionResourcesManaging = QampanionCoreFactory.default.makeResourcesManager()
        let qampanionDemoProjectManager = QampanionCoreFactory.default.makeDemoProjectManager()
        let qampanionSkillManager = QampanionCoreFactory.default.makeSkillManager()
        let qampanionAITokenProvider = QampanionCoreFactory.default.makeAITokenProvider()

        let projectProvider = ProjectProvider(dataStore: qampanionDataStore, projectManger: qampanionProjectManager)
        let testCaseProvider = TestCaseProvider(
            dataStore: qampanionDataStore, snapshotsManager: qampanionSnapshotsManager,
        )
        let testPlanProvider = TestPlanProvider(dataStore: qampanionDataStore)
        let stepProvider = StepProvider(dataStore: qampanionDataStore, snapshotsManager: qampanionSnapshotsManager)
        let snapshotThumbnailWorker = SnapshotThumbnailWorker(stepProvider: stepProvider)
        let actionProvider = ActionProvider(dataStore: qampanionDataStore)
        let excludedZoneProvider = ExcludedZoneProvider(dataStore: qampanionDataStore)
        let testResultProvider = TestResultProvider(dataStore: qampanionDataStore)
        let logsProvider = LogsProvider()
        let updateProjectWorker = UpdateProjectWorker(
            projectProvider: projectProvider,
            coreProjectManager: qampanionProjectManager,
            logsProvider: logsProvider,
        )
        let projectSessionWorker = ProjectSessionWorker(
            projectProvider: projectProvider,
            logsProvider: logsProvider,
            updateProjectWorker: updateProjectWorker,
        )
        let qampanionAnalyticsService = AnalyticsService()

        if let sparkleUpdater {
            DependencyManager.shared.register(SPUStandardUpdaterController.self, instance: sparkleUpdater)
        }

        DependencyManager.shared.register([
            (QampanionDataStoring.self, qampanionDataStore),
            (QampanionProjectManaging.self, qampanionProjectManager),
            (QampanionSnapshotsManaging.self, qampanionSnapshotsManager),
            (QampanionDevicesManaging.self, qampanionDevicesManager),
            (QampanionRuntimesManaging.self, qampanionRuntimesManager),
            (QampanionBundlesManaging.self, qampanionBundlesManager),
            (QampanionTestCasesManaging.self, qampanionTestCasesManager),
            (QampanionTestPlansManaging.self, qampanionTestPlansManager),
            (QampanionFlowGraphManaging.self, qampanionFlowGraphManager),
            (QampanionReportsManaging.self, qampanionReportsManager),
            (QampanionSystemUtilitiesManaging.self, qampanionSystemUtilitiesManager),
            (QampanionResourcesManaging.self, qampanionResourcesManaging),
            (QampanionDemoProjectManaging.self, qampanionDemoProjectManager),
            (QampanionSkillManaging.self, qampanionSkillManager),
            (AITokenProviding.self, qampanionAITokenProvider),
            (AnalyticsServicing.self, qampanionAnalyticsService),

            (ProjectProviding.self, projectProvider),
            (TestCaseProviding.self, testCaseProvider),
            (TestPlanProviding.self, testPlanProvider),
            (StepProviding.self, stepProvider),
            (ActionProviding.self, actionProvider),
            (ExcludedZoneProviding.self, excludedZoneProvider),
            (TestResultProviding.self, testResultProvider),
            (LogsProviding.self, logsProvider),
            (UpdateProjectWorking.self, updateProjectWorker),
            (SnapshotThumbnailWorking.self, snapshotThumbnailWorker),
        ])

        self.projectSessionWorker = projectSessionWorker

        qampanionAnalyticsService.track(eventName: .appLaunched)
    }
}

// MARK: - Private Methods

private extension QampanionApp {
    func openProject(_ url: URL) {
        Task {
            await projectSessionWorker.reset()
            openWindow(id: WindowType.project.rawValue, value: url)
        }
    }

    @ViewBuilder
    func systemSheetContentView(viewModel: EmptyStateViewModel, isPresented: Binding<Bool>) -> some View {
        VStack(alignment: .center, spacing: 24) {
            EmptyStateView(viewModel)

            Button("Common.OK") {
                isPresented.wrappedValue = false
            }
            .buttonStyle(.primary(.small))
            .frame(maxWidth: 250)
        }
        .padding()
    }
}
