//
//  QampanionCoreFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Logging

/// Creates the managers and providers of Core.
public protocol QampanionCoreFactoring: Sendable {
    /// Creates a manager for test cases.
    func makeTestCasesManager() throws -> QampanionTestCasesManaging
    /// Creates a manager for test plans.
    func makeTestPlansManager() throws -> QampanionTestPlansManaging
    /// Creates a manager for flow graphs.
    func makeFlowGraphManager() -> QampanionFlowGraphManaging
    /// Creates a manager for reports.
    func makeReportsManager() -> QampanionReportsManaging
    /// Creates a manager for projects.
    func makeProjectManager() -> QampanionProjectManaging
    /// Creates a manager for snapshots.
    func makeSnapshotsManager() -> QampanionSnapshotsManaging
    /// Creates a manager for devices.
    func makeDevicesManager() -> QampanionDevicesManaging
    /// Creates a manager for runtimes.
    func makeRuntimesManager() -> QampanionRuntimesManaging
    /// Creates a manager for app bundles.
    func makeBundlesManager() -> QampanionBundlesManaging
    /// Creates a manager for the demo project.
    func makeDemoProjectManager() -> QampanionDemoProjectManaging
    /// Creates a manager for app resources.
    func makeResourcesManager() -> QampanionResourcesManaging
    /// Creates a manager for the AI skill.
    func makeSkillManager() -> QampanionSkillManaging
    /// Creates a manager for AI requests.
    func makeAIManager() -> QampanionAIManaging
    /// Creates a provider of AI tokens.
    func makeAITokenProvider() -> AITokenProviding
    /// Returns the shared data store.
    func makeDataStore() -> QampanionDataStoring
    /// Creates a manager for system tools.
    func makeSystemUtilitiesManager() -> QampanionSystemUtilitiesManaging
}

public struct QampanionCoreFactory: QampanionCoreFactoring {
    // MARK: Static Properties

    public static let `default` = QampanionCoreFactory(bundlesUserDefaultsKey: "imported_bundles")
    public static let cli = QampanionCoreFactory(bundlesUserDefaultsKey: "cli_imported_bundles")

    // MARK: Properties

    private let bundlesUserDefaultsKey: String

    // MARK: Lifecycle

    init(bundlesUserDefaultsKey: String) {
        self.bundlesUserDefaultsKey = bundlesUserDefaultsKey

        LoggingSystem.bootstrap {
            FileLogHandler(
                label: $0,
                directoryProvider: DirectoryProvider(),
                fileStorageService: FileStorageService(),
            )
        }
    }

    // MARK: Functions

    public func makeDataStore() -> QampanionDataStoring {
        QampanionDataStore.default
    }

    public func makeTestCasesManager() -> QampanionTestCasesManaging {
        let dataStore = makeDataStore()
        let processService = SubprocessService()
        let appleDevicesService = AppleDevicesService(
            processService: processService,
            directoryProvider: DirectoryProvider(),
            fileStorageService: FileStorageService(),
        )
        let androidDevicesService = AndroidDevicesService(
            processService: processService,
            directoryProvider: DirectoryProvider(),
            fileStorageService: FileStorageService(),
        )
        let appleBundlesService = AppleBundlesService(
            processService: processService,
            fileStorageService: FileStorageService(),
            propertyListDecoder: PropertyListDecoder(),
        )
        let androidBundlesService = AndroidBundlesService(
            processService: processService,
            fileStorageService: FileStorageService(),
        )
        let snapshotsService = SnapshotsService()
        let bashScriptService = BashScriptService(processService: processService)

        let testResultsStorageService = TestResultsStorageService(
            directoryProvider: DirectoryProvider(),
            fileStorageService: FileStorageService(decoder: .qampanion, encoder: .qampanion),
        )

        let executionWorker = TestCaseExecutionWorker(
            dataStore: dataStore,
            appleDevicesService: appleDevicesService,
            androidDevicesService: androidDevicesService,
            appleBundlesService: appleBundlesService,
            androidBundlesService: androidBundlesService,
            snapshotsService: snapshotsService,
            snapshotsStorageService: SnapshotsStorageService.default,
            testResultsStorageService: testResultsStorageService,
            bashScriptService: bashScriptService,
            selfHealingService: SelfHealingService(aiService: AIService(directoryProvider: DirectoryProvider())),
            aiTokenProvider: makeAITokenProvider(),
        )

        return QampanionTestCasesManager(
            dataStore: dataStore,
            appleDevicesService: appleDevicesService,
            androidDevicesService: androidDevicesService,
            appleBundlesService: appleBundlesService,
            androidBundlesService: androidBundlesService,
            snapshotsService: snapshotsService,
            testResultsStorageService: testResultsStorageService,
            executionWorker: executionWorker,
        )
    }

    public func makeTestPlansManager() -> QampanionTestPlansManaging {
        let dataStore = makeDataStore()
        let processService = SubprocessService()
        let appleDevicesService = AppleDevicesService(
            processService: processService,
            directoryProvider: DirectoryProvider(),
            fileStorageService: FileStorageService(),
        )
        let androidDevicesService = AndroidDevicesService(
            processService: processService,
            directoryProvider: DirectoryProvider(),
            fileStorageService: FileStorageService(),
        )
        let appleBundlesService = AppleBundlesService(
            processService: processService,
            fileStorageService: FileStorageService(),
            propertyListDecoder: PropertyListDecoder(),
        )
        let androidBundlesService = AndroidBundlesService(
            processService: processService,
            fileStorageService: FileStorageService(),
        )
        let snapshotsService = SnapshotsService()
        let bashScriptService = BashScriptService(processService: processService)

        let testResultsStorageService = TestResultsStorageService(
            directoryProvider: DirectoryProvider(),
            fileStorageService: FileStorageService(decoder: .qampanion, encoder: .qampanion),
        )

        let executionWorker = TestCaseExecutionWorker(
            dataStore: dataStore,
            appleDevicesService: appleDevicesService,
            androidDevicesService: androidDevicesService,
            appleBundlesService: appleBundlesService,
            androidBundlesService: androidBundlesService,
            snapshotsService: snapshotsService,
            snapshotsStorageService: SnapshotsStorageService.default,
            testResultsStorageService: testResultsStorageService,
            bashScriptService: bashScriptService,
            selfHealingService: SelfHealingService(aiService: AIService(directoryProvider: DirectoryProvider())),
            aiTokenProvider: makeAITokenProvider(),
        )

        return QampanionTestPlansManager(
            dataStore: dataStore,
            testResultsStorageService: testResultsStorageService,
            executionWorker: executionWorker,
        )
    }

    public func makeFlowGraphManager() -> QampanionFlowGraphManaging {
        QampanionFlowGraphManager(dataStore: makeDataStore())
    }

    public func makeReportsManager() -> QampanionReportsManaging {
        let fileStorageService = FileStorageService(decoder: .qampanion, encoder: .qampanion)
        let directoryProvider = DirectoryProvider()

        return QampanionReportsManager(
            directoryProvider: directoryProvider,
            testResultsStorageService: TestResultsStorageService(
                directoryProvider: directoryProvider,
                fileStorageService: fileStorageService,
            ),
            fileStorageService: fileStorageService,
            reportRenderingService: ReportRenderingService(),
            reportGIFService: ReportGIFService(),
        )
    }

    public func makeProjectManager() -> QampanionProjectManaging {
        QampanionProjectManager(
            fileStorageService: FileStorageService(decoder: .qampanion, encoder: .qampanion)
        )
    }

    public func makeSnapshotsManager() -> QampanionSnapshotsManaging {
        QampanionSnapshotsManager(
            snapshotsStorageService: SnapshotsStorageService.default
        )
    }

    public func makeDevicesManager() -> QampanionDevicesManaging {
        QampanionDevicesManager(
            appleDevicesService: AppleDevicesService(
                processService: SubprocessService(),
                directoryProvider: DirectoryProvider(),
                fileStorageService: FileStorageService(),
            ),
            androidDevicesService: AndroidDevicesService(
                processService: SubprocessService(),
                directoryProvider: DirectoryProvider(),
                fileStorageService: FileStorageService(),
            ),
        )
    }

    public func makeRuntimesManager() -> QampanionRuntimesManaging {
        QampanionRuntimesManager(
            appleRuntimesService: AppleRuntimesService(
                processService: SubprocessService()
            ),
            androidRuntimesService: AndroidRuntimesService(
                processService: SubprocessService()
            ),
        )
    }

    public func makeBundlesManager() -> QampanionBundlesManaging {
        QampanionBundlesManager(
            appleBundlesService: AppleBundlesService(
                processService: SubprocessService(),
                fileStorageService: FileStorageService(),
                propertyListDecoder: PropertyListDecoder(),
            ),
            androidBundlesService: AndroidBundlesService(
                processService: SubprocessService(),
                fileStorageService: FileStorageService(),
            ),
            fileStorageService: FileStorageService(),
            zipArchiveService: ZipArchiveService(
                processService: SubprocessService()
            ),
            directoryProvider: DirectoryProvider(),
            bundles: StorageWrapper(.local(bundlesUserDefaultsKey), value: []),
        )
    }

    public func makeSystemUtilitiesManager() -> QampanionSystemUtilitiesManaging {
        let fileStorageService = FileStorageService()
        return QampanionSystemUtilitiesManager(
            processService: SubprocessService(),
            fileStorageService: fileStorageService,
            releaseArchiveService: ReleaseArchiveService(
                downloadService: DownloadService(fileStorageService: fileStorageService),
                fileStorageService: fileStorageService,
                processService: SubprocessService(),
            ),
            directoryProvider: DirectoryProvider(),
        )
    }

    public func makeDemoProjectManager() -> QampanionDemoProjectManaging {
        let fileStorageService = FileStorageService()
        return QampanionDemoProjectManager(
            directoryProvider: DirectoryProvider(),
            fileStorageService: fileStorageService,
            releaseArchiveService: ReleaseArchiveService(
                downloadService: DownloadService(fileStorageService: fileStorageService),
                fileStorageService: fileStorageService,
                processService: SubprocessService(),
            ),
        )
    }

    public func makeResourcesManager() -> QampanionResourcesManaging {
        QampanionResourcesManager(
            directoryProvider: DirectoryProvider(),
            fileStorageService: FileStorageService(),
        )
    }

    public func makeSkillManager() -> QampanionSkillManaging {
        let fileStorageService = FileStorageService()
        return QampanionSkillManager(
            directoryProvider: DirectoryProvider(),
            fileStorageService: fileStorageService,
            releaseArchiveService: ReleaseArchiveService(
                downloadService: DownloadService(fileStorageService: fileStorageService),
                fileStorageService: fileStorageService,
                processService: SubprocessService(),
            ),
        )
    }

    public func makeAIManager() -> QampanionAIManaging {
        QampanionAIManager(
            dataStore: makeDataStore(),
            aiService: AIService(directoryProvider: DirectoryProvider()),
            aiTokenProvider: makeAITokenProvider(),
        )
    }

    public func makeAITokenProvider() -> AITokenProviding {
        AITokenProvider()
    }
}
