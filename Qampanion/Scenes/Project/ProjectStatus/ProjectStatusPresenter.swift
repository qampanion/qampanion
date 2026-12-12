//
//  ProjectStatusPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

protocol ProjectStatusPresenting: Actor, Sendable {
    func restoreState() async -> ProjectStatusModels.RestoreStateViewModel
    func loadDevices() async -> ProjectStatusModels.DevicesViewModel
    func reloadDevices() async -> ProjectStatusModels.DevicesViewModel
    func loadBundles(for deviceID: DeviceViewModel.ID?) async -> ProjectStatusModels.BundlesViewModel
    func loadHealthStatus() async -> HealthStatusViewModel
    func loadDeviceStatus(_ deviceID: DeviceViewModel.ID) async throws(ProjectStatusError) -> DeviceStatusType
    func saveSelectedDevice(_ deviceID: DeviceViewModel.ID?) async throws
    func saveSelectedBundle(_ bundleID: BundleViewModel.ID?) async throws
    func reinstallApplication(deviceID: Device.ID?, bundleID: AppBundle.ID?) async throws(ProjectStatusError)
}

actor ProjectStatusPresenter: ProjectStatusPresenting {
    // MARK: Properties

    private let projectProvider: ProjectProviding
    private let logsProvider: LogsProviding

    private let coreDevicesManager: QampanionDevicesManaging
    private let coreBundlesManager: QampanionBundlesManaging
    private let coreSystemUtilitiesManager: QampanionSystemUtilitiesManaging

    @StorageWrapper
    private var devices: [Device]

    @StorageWrapper
    private var bundles: [AppBundle]

    @StorageWrapper
    private var lastSelectedDeviceID: Device.ID?

    @StorageWrapper
    private var lastSelectedBundleID: AppBundle.ID?

    // MARK: Lifecycle

    init(
        projectProvider: ProjectProviding,
        logsProvider: LogsProviding,
        coreDevicesManager: QampanionDevicesManaging,
        coreBundlesManager: QampanionBundlesManaging,
        coreSystemUtilitiesManager: QampanionSystemUtilitiesManaging,
        devices: StorageWrapper<[Device]>,
        bundles: StorageWrapper<[AppBundle]>,
        lastSelectedDeviceID: StorageWrapper<Device.ID?>,
        lastSelectedBundleID: StorageWrapper<AppBundle.ID?>,
    ) {
        self.projectProvider = projectProvider
        self.logsProvider = logsProvider
        self.coreDevicesManager = coreDevicesManager
        self.coreBundlesManager = coreBundlesManager
        self.coreSystemUtilitiesManager = coreSystemUtilitiesManager
        self._devices = devices
        self._bundles = bundles
        self._lastSelectedDeviceID = lastSelectedDeviceID
        self._lastSelectedBundleID = lastSelectedBundleID
    }

    // MARK: Functions

    func restoreState() async -> ProjectStatusModels.RestoreStateViewModel {
        let mappedDevices = devices.map {
            DeviceViewModel(
                id: $0.id,
                name: $0.name,
                icon: $0.operatingSystem.icon,
                operatingSystem: $0.operatingSystem,
                kind: $0.kind,
            )
        }

        let bundleViewModels = bundles.map {
            BundleViewModel(
                id: $0.id,
                name: $0.name,
                fullName: "\($0.name) (\($0.version))",
                icon: .deviceApp,
            )
        }

        return ProjectStatusModels.RestoreStateViewModel(
            devices: mappedDevices,
            bundles: bundleViewModels,
            selectedDeviceID: lastSelectedDeviceID,
            selectedBundleID: lastSelectedBundleID,
        )
    }

    func loadDevices() async -> ProjectStatusModels.DevicesViewModel {
        await fetchDevices()
    }

    func reloadDevices() async -> ProjectStatusModels.DevicesViewModel {
        let viewModel = await fetchDevices()
        await logsProvider.push(.info, message: "Scene.ProjectStatus.Log.DevicesReloaded")
        return viewModel
    }

    func loadBundles(for deviceID: DeviceViewModel.ID?) async -> ProjectStatusModels.BundlesViewModel {
        guard let deviceID else {
            return ProjectStatusModels.BundlesViewModel(
                bundles: [],
                selectedBundleID: nil,
            )
        }

        let selectedDevice = devices.first { $0.id == deviceID }

        bundles =
            if let selectedDevice {
                await coreBundlesManager.loadList(for: selectedDevice)
            } else {
                []
            }

        let lastSelectedBundle = bundles.first { $0.id == lastSelectedBundleID }
        let selectedBundle = lastSelectedBundle ?? bundles.first

        await projectProvider.setActiveBundle(selectedBundle)

        let bundleViewModels = bundles.map {
            BundleViewModel(
                id: $0.id,
                name: $0.name,
                fullName: "\($0.name) (\($0.version))",
                icon: .deviceApp,
            )
        }

        return ProjectStatusModels.BundlesViewModel(
            bundles: bundleViewModels,
            selectedBundleID: selectedBundle?.id,
        )
    }

    func loadDeviceStatus(_ deviceID: Device.ID) async throws(ProjectStatusError) -> DeviceStatusType {
        guard let device = devices.first(where: { $0.id == deviceID }) else {
            throw ProjectStatusError.deviceNotFound
        }

        do {
            return try await coreDevicesManager.loadDeviceStatus(for: device)
        } catch {
            await logsProvider.push(
                .error, message: "Scene.ProjectStatus.Log.DeviceStatusFailed_\(error.localizedDescription)",
            )
            return .shutdown
        }
    }

    func loadHealthStatus() async -> HealthStatusViewModel {
        var settingsPage: SettingsContainerView.Pages = .general

        let bundles = await coreBundlesManager.loadList()
        let healthStatus = await coreSystemUtilitiesManager.loadHealthStatus()

        if bundles.isEmpty {
            settingsPage = .bundles
            await logsProvider.push(.warning, message: "Scene.ProjectStatus.Log.NoBundlesAvailable")
        }

        if devices.isEmpty {
            settingsPage = .devices
            await logsProvider.push(.warning, message: "Scene.ProjectStatus.Log.NoDevicesAvailable")
        }

        if !healthStatus.isHealthy {
            settingsPage = .dependencies
            await logsProvider.push(.warning, message: "Scene.ProjectStatus.Log.UtilitiesHealthCheckFailed")
        }

        return HealthStatusViewModel(
            isHealthy: healthStatus.isHealthy && devices.isNotEmpty && bundles.isNotEmpty,
            settingsPage: settingsPage,
        )
    }

    func saveSelectedDevice(_ deviceID: Device.ID?) async throws {
        lastSelectedDeviceID = deviceID

        if let deviceID {
            let devices = await coreDevicesManager.loadDevices()
            let activeDevice = devices.first(where: { $0.id == deviceID })
            await projectProvider.setActiveDevice(activeDevice)
        }
    }

    func saveSelectedBundle(_ bundleID: AppBundle.ID?) async throws {
        lastSelectedBundleID = bundleID

        if let bundleID {
            let activeBundle = bundles.first(where: { $0.id == bundleID })
            await projectProvider.setActiveBundle(activeBundle)
        }
    }

    func reinstallApplication(deviceID: Device.ID?, bundleID: AppBundle.ID?) async throws(ProjectStatusError) {
        guard let deviceID, let device = devices.first(where: { $0.id == deviceID }) else {
            throw ProjectStatusError.deviceNotFound
        }
        guard let bundleID, let bundle = bundles.first(where: { $0.id == bundleID }) else {
            throw ProjectStatusError.bundleNotFound
        }

        await logsProvider.push(.info, message: "Scene.ProjectStatus.Log.AppInstallStarted")

        do {
            let deviceStatus = try await coreDevicesManager.loadDeviceStatus(for: device)
            if deviceStatus == .shutdown {
                try await coreDevicesManager.boot(device)
            }
            try await coreBundlesManager.reinstall(bundle, on: device)
            await logsProvider.push(.info, message: "Scene.ProjectStatus.Log.AppInstallFinished")
        } catch {
            await logsProvider.push(
                .error, message: "Scene.ProjectStatus.Log.AppInstallFailed_\(error.localizedDescription)",
            )
            throw ProjectStatusError.reinstallFailed(error)
        }
    }
}

// MARK: - Private Methods

private extension ProjectStatusPresenter {
    func fetchDevices() async -> ProjectStatusModels.DevicesViewModel {
        devices = await coreDevicesManager.loadDevices()

        let mappedDevices = devices.map {
            DeviceViewModel(
                id: $0.id,
                name: $0.name,
                icon: $0.operatingSystem.icon,
                operatingSystem: $0.operatingSystem,
                kind: $0.kind,
            )
        }

        let lastSelectedDevice = devices.first { $0.id == lastSelectedDeviceID }
        let selectedDevice = lastSelectedDevice ?? devices.first

        await projectProvider.setActiveDevice(selectedDevice)

        return ProjectStatusModels.DevicesViewModel(
            devices: mappedDevices,
            selectedDeviceID: selectedDevice?.id,
        )
    }
}
