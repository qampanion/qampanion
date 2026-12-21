//
//  WelcomeInstructionPresenter.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import QampanionCore
import SwiftUI

protocol WelcomeInstructionPresenting: Actor, Sendable {
    func loadViewModel() async -> ViewState<WelcomeInstructionViewModel>
    func createTestCase() async throws
}

actor WelcomeInstructionPresenter: WelcomeInstructionPresenting {
    // MARK: Properties

    private let testCaseProvider: TestCaseProviding
    private let coreSystemUtilitiesManager: QampanionSystemUtilitiesManaging
    private let coreDevicesManager: QampanionDevicesManaging
    private let coreBundlesManager: QampanionBundlesManaging
    private let analyticsService: AnalyticsServicing

    // MARK: Lifecycle

    init(
        testCaseProvider: TestCaseProviding,
        coreSystemUtilitiesManager: QampanionSystemUtilitiesManaging,
        coreDevicesManager: QampanionDevicesManaging,
        coreBundlesManager: QampanionBundlesManaging,
        analyticsService: AnalyticsServicing,
    ) {
        self.testCaseProvider = testCaseProvider
        self.coreSystemUtilitiesManager = coreSystemUtilitiesManager
        self.coreDevicesManager = coreDevicesManager
        self.coreBundlesManager = coreBundlesManager
        self.analyticsService = analyticsService
    }

    // MARK: Functions

    func loadViewModel() async -> ViewState<WelcomeInstructionViewModel> {
        let healthStatus = await coreSystemUtilitiesManager.loadHealthStatus()
        let additionals = analyticsHealthStatusAdditionals(status: healthStatus)

        analyticsService.track(eventName: .welcomeInstructionOpened, additionals: additionals)

        async let dependenciesStatusViewModel = loadDependenciesStatus(healthStatus: healthStatus)
        async let devicesStatusViewModel = loadDevicesStatus()
        async let bundlesStatusViewModel = loadBundlesStatus()

        let viewModel = WelcomeInstructionViewModel(
            dependenciesStatus: await dependenciesStatusViewModel,
            devicesStatus: await devicesStatusViewModel,
            bundlesStatus: await bundlesStatusViewModel,
        )

        return .default(viewModel)
    }

    func createTestCase() async throws {
        let testCase = TestCase(
            name: String(localized: "Scene.WelcomeInstruction.NewTestCase"),
            description: nil,
            steps: [],
            parameters: TestCaseParameters(),
            defaultValues: TestCaseDefaultValues(),
            deviceParameters: nil,
        )

        try await testCaseProvider.create(testCase)
    }
}

// MARK: - Private Methods

private extension WelcomeInstructionPresenter {
    func analyticsHealthStatusAdditionals(status: SystemUtilitiesHealthStatus) -> [String: String] {
        var additionals: [String: String] = ["isHealthy": "\(status.isHealthy)"]

        let installedUtilities = status.utilities.filter { $0.isInstalled }
        let utilityNames = installedUtilities.map { $0.type.rawValue }.joined(separator: ", ")

        if !utilityNames.isEmpty {
            additionals["installed_utilities"] = utilityNames
        }

        return additionals
    }

    func loadDependenciesStatus(
        healthStatus: SystemUtilitiesHealthStatus
    ) async -> WelcomeInstructionViewModel.Status {
        let allUtilities = healthStatus.utilities
        let healthyCount = allUtilities.filter { $0.isInstalled }.count
        let totalCount = allUtilities.count

        let appleUtilities = allUtilities.filter { $0.type.platform == .apple }
        let androidUtilities = allUtilities.filter { $0.type.platform == .android }

        let hasAllAppleUtilities = !appleUtilities.isEmpty && appleUtilities.allSatisfy { $0.isInstalled }
        let hasAllAndroidUtilities = !androidUtilities.isEmpty && androidUtilities.allSatisfy { $0.isInstalled }

        let dependenciesStatus: WelcomeInstructionModels.SetupStatusType
        if hasAllAppleUtilities && hasAllAndroidUtilities {
            dependenciesStatus = .success
        } else if hasAllAppleUtilities || hasAllAndroidUtilities {
            dependenciesStatus = .warning
        } else {
            dependenciesStatus = .error
        }

        let statusText: String
        let detailText: String?

        switch dependenciesStatus {
        case .success:
            statusText = String(
                localized: "Scene.WelcomeInstruction.DependenciesStatusSuccess \(healthyCount) \(totalCount)"
            )
            detailText = String(localized: "Scene.WelcomeInstruction.DependenciesDetailSuccess")
        case .warning:
            statusText = String(
                localized: "Scene.WelcomeInstruction.DependenciesStatusWarning \(healthyCount) \(totalCount)"
            )
            if hasAllAppleUtilities {
                detailText = String(localized: "Scene.WelcomeInstruction.DependenciesDetailAppleOnly")
            } else if hasAllAndroidUtilities {
                detailText = String(localized: "Scene.WelcomeInstruction.DependenciesDetailAndroidOnly")
            } else {
                detailText = nil
            }
        case .error:
            statusText = String(
                localized: "Scene.WelcomeInstruction.DependenciesStatusError \(healthyCount) \(totalCount)"
            )
            detailText = String(localized: "Scene.WelcomeInstruction.DependenciesDetailError")
        }

        return WelcomeInstructionViewModel.Status(
            type: dependenciesStatus,
            statusText: statusText,
            detailText: detailText,
        )
    }

    func loadDevicesStatus() async -> WelcomeInstructionViewModel.Status {
        let devices = await coreDevicesManager.loadDevices()
        var iosDevicesCount = 0
        var androidDevicesCount = 0

        for device in devices {
            switch device.operatingSystem {
            case .ios, .watchos:
                iosDevicesCount += 1
            case .android:
                androidDevicesCount += 1
            case .macos:
                break
            }
        }

        let devicesStatus: WelcomeInstructionModels.SetupStatusType
        if iosDevicesCount == 0 && androidDevicesCount == 0 {
            devicesStatus = .error
        } else if iosDevicesCount > 0 && androidDevicesCount > 0 {
            devicesStatus = .success
        } else {
            devicesStatus = .warning
        }

        var devicesParts: [String] = []
        if iosDevicesCount > 0 {
            devicesParts.append(String(localized: "Scene.WelcomeInstruction.IOSDevicesCount \(iosDevicesCount)"))
        }
        if androidDevicesCount > 0 {
            devicesParts.append(
                String(localized: "Scene.WelcomeInstruction.AndroidDevicesCount \(androidDevicesCount)")
            )
        }

        let statusText: String =
            devicesParts.isEmpty
                ? String(localized: "Scene.WelcomeInstruction.DevicesNoDevices")
                : devicesParts.joined(separator: ", ")

        let detailText: String?

        switch devicesStatus {
        case .success:
            detailText = String(localized: "Scene.WelcomeInstruction.DevicesDetailSuccess")
        case .warning:
            if iosDevicesCount > 0 {
                detailText = String(localized: "Scene.WelcomeInstruction.DevicesDetailIOSOnly")
            } else if androidDevicesCount > 0 {
                detailText = String(localized: "Scene.WelcomeInstruction.DevicesDetailAndroidOnly")
            } else {
                detailText = nil
            }
        case .error:
            detailText = String(localized: "Scene.WelcomeInstruction.DevicesDetailError")
        }

        return WelcomeInstructionViewModel.Status(
            type: devicesStatus,
            statusText: statusText,
            detailText: detailText,
        )
    }

    func loadBundlesStatus() async -> WelcomeInstructionViewModel.Status {
        let bundles = await coreBundlesManager.loadList()

        let statusType: WelcomeInstructionModels.SetupStatusType
        let statusText: String
        let detailText: String

        if bundles.isNotEmpty {
            statusType = .success
            statusText = String(localized: "Scene.WelcomeInstruction.BundlesCount_\(bundles.count)")
            detailText = String(localized: "Scene.WelcomeInstruction.BundlesDetailSuccess")
        } else {
            statusType = .error
            statusText = String(localized: "Scene.WelcomeInstruction.BundlesNoBundles")
            detailText = String(localized: "Scene.WelcomeInstruction.BundlesDetailError")
        }

        return WelcomeInstructionViewModel.Status(
            type: statusType,
            statusText: statusText,
            detailText: detailText,
        )
    }
}
