//
//  DependenciesSettingsPresenter.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import Foundation
import QampanionCore

protocol DependenciesSettingsPresenting: Actor, Sendable {
    func loadSystemHealth() async -> ViewState<DependenciesSettingsModels.ScreenViewModel>
    func resolveDependencies(for platformID: DependenciesSettingsModels.PlatformViewModel.ID) -> AsyncThrowingStream<
        Int?, any Error,
    >
}

actor DependenciesSettingsPresenter: DependenciesSettingsPresenting {
    // MARK: Properties

    private let coreSystemUtilitiesManager: QampanionSystemUtilitiesManaging
    private let coreDevicesManager: QampanionDevicesManaging
    private let analyticsService: AnalyticsServicing

    // MARK: Lifecycle

    init(
        coreSystemUtilitiesManager: QampanionSystemUtilitiesManaging,
        coreDevicesManager: QampanionDevicesManaging,
        analyticsService: AnalyticsServicing,
    ) {
        self.coreSystemUtilitiesManager = coreSystemUtilitiesManager
        self.coreDevicesManager = coreDevicesManager
        self.analyticsService = analyticsService
    }

    // MARK: Functions

    func loadSystemHealth() async -> ViewState<DependenciesSettingsModels.ScreenViewModel> {
        let healthStatus = await coreSystemUtilitiesManager.loadHealthStatus()
        let toolsDirectoryURL = await coreSystemUtilitiesManager.toolsDirectoryURL
        let viewModel = mapHealthStatusToViewModel(healthStatus, toolsDirectoryURL: toolsDirectoryURL)

        let additionals = analyticsHealthStatusAdditionals(status: healthStatus)
        analyticsService.track(eventName: .dependencyScreenSystemHealthChecked, additionals: additionals)

        return .default(viewModel)
    }

    func resolveDependencies(for platformID: String) -> AsyncThrowingStream<Int?, any Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                guard let platform = SystemUtilityPlatform(rawValue: platformID) else {
                    continuation.finish()
                    return
                }

                analyticsService.track(
                    eventName: .dependencyInstallationStarted,
                    additionals: ["platform": platform.rawValue],
                )

                do {
                    try await coreSystemUtilitiesManager.resolve(for: platform) { progress in
                        if let progress {
                            continuation.yield(Int(progress * 100))
                        } else {
                            continuation.yield(nil)
                        }
                    }

                    analyticsService.track(
                        eventName: .dependencyInstallationCompleted,
                        additionals: ["platform": platform.rawValue, "status": "success"],
                    )

                    continuation.finish()
                } catch QampanionSystemUtilitiesManagerError.cancelled {
                    continuation.finish(throwing: CancellationError())
                } catch {
                    analyticsService.track(
                        eventName: .dependencyInstallationCompleted,
                        additionals: [
                            "platform": platform.rawValue,
                            "status": "failed",
                            "failure_reason": error.localizedDescription,
                        ],
                    )

                    continuation.finish(throwing: error)
                }
            }

            continuation.onTermination = { _ in
                task.cancel()
            }
        }
    }
}

// MARK: - Private Methods

private extension DependenciesSettingsPresenter {
    func mapHealthStatusToViewModel(
        _ status: SystemUtilitiesHealthStatus,
        toolsDirectoryURL: URL,
    ) -> DependenciesSettingsModels.ScreenViewModel {
        let unresolvedPlatforms = status.utilities
            .filter { !$0.isInstalled }
            .map { $0.type.platform }
            .unique

        let applePlatform = DependenciesSettingsModels.PlatformViewModel(
            id: SystemUtilityPlatform.apple.rawValue,
            name: "Scene.DependenciesSettings.Platform.AppleTitle",
            utilities: status.utilities
                .filter {
                    $0.type.platform == .apple
                }
                .map(mapUtilityToViewModel),
            isHealthy: !unresolvedPlatforms.contains(.apple),
        )

        let androidPlatform = DependenciesSettingsModels.PlatformViewModel(
            id: SystemUtilityPlatform.android.rawValue,
            name: "Scene.DependenciesSettings.Platform.AndroidTitle",
            utilities: status.utilities
                .filter {
                    $0.type.platform == .android
                }
                .map(mapUtilityToViewModel),
            isHealthy: !unresolvedPlatforms.contains(.android),
        )

        return DependenciesSettingsModels.ScreenViewModel(
            platforms: [
                applePlatform,
                androidPlatform,
            ],
            toolsDirectoryURL: toolsDirectoryURL,
        )
    }

    func mapUtilityToViewModel(_ utility: SystemUtility) -> DependenceCellView.ViewModel {
        DependenceCellView.ViewModel(
            id: utility.id,
            name: utility.type.description,
            indicatorColor: utility.isInstalled ? .green : .error,
            version: utility.version ?? String(localized: "Scene.DependenciesSettings.UtilityVersionUnspecified"),
            instruction: mapUtilityToInstruction(utility),
            licenseLink: mapUtilityToLicenseLink(utility),
        )
    }

    func mapUtilityToLicenseLink(_ utility: SystemUtility) -> AttributedString? {
        guard let licenseURL = utility.type.licenseURL else {
            return nil
        }

        var link = AttributedString(localized: "Scene.DependenciesSettings.LicenseLinkTitle")
        link.link = licenseURL
        return link
    }

    func mapUtilityToInstruction(_ utility: SystemUtility) -> LocalizedStringResource {
        switch utility.type {
        case .xcode:
            "Scene.DependenciesSettings.UtilityInstruction.XcodeToolsDescription"
        case .axe:
            "Scene.DependenciesSettings.UtilityInstruction.AxeDescription"
        case .java:
            "Scene.DependenciesSettings.UtilityInstruction.JavaDescription"
        case .androidSDKManager:
            "Scene.DependenciesSettings.UtilityInstruction.AndroidSDKManagerDescription"
        case .androidEmulator:
            "Scene.DependenciesSettings.UtilityInstruction.AndroidEmulatorDescription"
        case .androidPlatformTools:
            "Scene.DependenciesSettings.UtilityInstruction.AndroidPlatformToolsDescription"
        case .androidCmdlineTools:
            "Scene.DependenciesSettings.UtilityInstruction.AndroidCmdlineToolsDescription"
        case .androidBuildTools:
            "Scene.DependenciesSettings.UtilityInstruction.AndroidBuildToolsDescription"
        }
    }

    func analyticsHealthStatusAdditionals(status: SystemUtilitiesHealthStatus) -> [String: String] {
        var additionals: [String: String] = ["isHealthy": "\(status.isHealthy)"]

        let installedUtilities = status.utilities.filter { $0.isInstalled }
        let utilityNames = installedUtilities.map { $0.type.rawValue }.joined(separator: ", ")

        if !utilityNames.isEmpty {
            additionals["installed_utilities"] = utilityNames
        }

        return additionals
    }
}
