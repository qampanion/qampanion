//
//  ProjectFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct ProjectFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let projectURL: URL?
    }

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var projectProvider: ProjectProviding
        @InjectDependency
        var testCaseProvider: TestCaseProviding
        @InjectDependency
        var testPlanProvider: TestPlanProviding
        @InjectDependency
        var stepProvider: StepProviding
        @InjectDependency
        var testResultProvider: TestResultProviding
        @InjectDependency
        var coreProjectManager: QampanionProjectManaging
        @InjectDependency
        var coreDevicesManager: QampanionDevicesManaging
        @InjectDependency
        var coreBundlesManager: QampanionBundlesManaging
        @InjectDependency
        var coreTestCasesManager: QampanionTestCasesManaging
        @InjectDependency
        var coreTestPlansManager: QampanionTestPlansManaging
        @InjectDependency
        var coreReportsManager: QampanionReportsManaging
        @InjectDependency
        var logsProvider: LogsProviding
        @InjectDependency
        var updateProjectWorker: UpdateProjectWorking
        @InjectDependency
        var analyticsService: AnalyticsServicing
        @StorageWrapper(.local(UserDefaultsKey.lastOpenedProjectURL.rawValue), value: nil)
        var lastProjectURL: URL?

        if let projectURL = context.projectURL {
            lastProjectURL = projectURL
        }

        let presenter = ProjectPresenter(
            projectProvider: projectProvider,
            testCaseProvider: testCaseProvider,
            testPlanProvider: testPlanProvider,
            stepProvider: stepProvider,
            testResultProvider: testResultProvider,
            logsProvider: logsProvider,
            coreProjectManager: coreProjectManager,
            coreDevicesManager: coreDevicesManager,
            coreBundlesManager: coreBundlesManager,
            coreTestCasesManager: coreTestCasesManager,
            coreTestPlansManager: coreTestPlansManager,
            coreReportsManager: coreReportsManager,
            updateProjectWorker: updateProjectWorker,
            analyticsService: analyticsService,
            recentProjects: StorageWrapper(.local(UserDefaultsKey.recentProjects.rawValue), value: []),
        )

        return ProjectView(
            presenter: presenter,
            projectURL: context.projectURL ?? lastProjectURL,
        )
    }
}
