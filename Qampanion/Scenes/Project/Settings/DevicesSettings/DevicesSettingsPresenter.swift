//
//  DevicesSettingsPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import QampanionCore

protocol DevicesSettingsPresenting: Sendable {
    var creatableOperatingSystems: [OperatingSystemType] { get }

    func fetchData() async -> ViewState<[DevicesSettingsModels.DeviceItemViewModel]>
    func loadRuntimes(for system: OperatingSystemType) async throws(DevicesSettingsError) -> [DevicesSettingsModels
        .RuntimeViewModel]
    func createDevice(
        by name: String,
        operatingSystem: OperatingSystemType,
        runtimeID: DevicesSettingsModels.RuntimeViewModel.ID?,
        deviceTypeID: DevicesSettingsModels.SupportedDeviceViewModel.ID?,
    ) async throws -> EmptyStateViewModel
    func removeDevice(with id: DevicesSettingsModels.DeviceItemViewModel.ID) async throws
    func bootDevice(with id: DevicesSettingsModels.DeviceItemViewModel.ID) async throws
    func shutdownDevice(with id: DevicesSettingsModels.DeviceItemViewModel.ID) async throws
    func checkConnection(with id: DevicesSettingsModels.DeviceItemViewModel.ID) async throws
        -> DevicesSettingsModels.DeviceItemViewModel
    func downloadRuntime(for system: OperatingSystemType) async throws
    func loadPermissions() async -> [DevicesSettingsModels.PermissionViewModel]
    func requestPermission(with id: DevicesSettingsModels.PermissionViewModel.ID) async
}

struct DevicesSettingsPresenter: DevicesSettingsPresenting {
    // MARK: Properties

    private let coreDevicesManager: QampanionDevicesManaging
    private let coreRuntimesManager: QampanionRuntimesManaging
    private let analyticsService: AnalyticsServicing

    @StorageWrapper
    private var devices: [Device]

    // MARK: Computed Properties

    var creatableOperatingSystems: [OperatingSystemType] {
        OperatingSystemType.allCases.filter { $0 != .macos }
    }

    private var emptyStateViewModel: EmptyStateViewModel {
        EmptyStateViewModel.empty(
            with: "Scene.DevicesSettings.EmptyState.Title",
            description: "Scene.DevicesSettings.EmptyState.Description",
            icon: .image(.emptyStateSettingsDevices, size: 42),
        )
    }

    // MARK: Lifecycle

    init(
        coreDevicesManager: QampanionDevicesManaging,
        coreRuntimesManager: QampanionRuntimesManaging,
        analyticsService: AnalyticsServicing,
        devices: StorageWrapper<[Device]>,
    ) {
        self.coreDevicesManager = coreDevicesManager
        self.coreRuntimesManager = coreRuntimesManager
        self.analyticsService = analyticsService
        self._devices = devices
    }

    // MARK: Functions

    func fetchData() async -> ViewState<[DevicesSettingsModels.DeviceItemViewModel]> {
        devices = await coreDevicesManager.loadDevices()

        guard !devices.isEmpty else {
            return .empty(emptyStateViewModel)
        }

        return .default(devices.map { makeViewModel(for: $0, status: $0.status) })
    }

    func loadRuntimes(for system: OperatingSystemType) async throws(DevicesSettingsError) -> [DevicesSettingsModels
        .RuntimeViewModel] {
        do {
            let runtimes = try await coreRuntimesManager.loadRuntimes(for: system)
            let runtimesViewModels = runtimes.map { runtime in
                DevicesSettingsModels.RuntimeViewModel(
                    id: runtime.id,
                    name: runtime.name,
                    supportedDevices: runtime.supportedDevices.map { device in
                        DevicesSettingsModels.SupportedDeviceViewModel(id: device.id, name: device.name)
                    },
                )
            }

            return runtimesViewModels
        } catch {
            throw DevicesSettingsError.loadingFailed(error)
        }
    }

    func createDevice(
        by name: String,
        operatingSystem: OperatingSystemType,
        runtimeID: DevicesSettingsModels.RuntimeViewModel.ID?,
        deviceTypeID: DevicesSettingsModels.SupportedDeviceViewModel.ID?,
    ) async throws -> EmptyStateViewModel {
        guard name.isNotEmpty, let runtimeID, let deviceTypeID else {
            throw DevicesSettingsError.creatingDeviceMissingParameters
        }

        let runtimes = try await coreRuntimesManager.loadRuntimes(for: operatingSystem)

        let runtime = runtimes.first { $0.id == runtimeID }
        let supportedDevice = runtime?.supportedDevices.first { $0.id == deviceTypeID }

        guard let runtime, let supportedDevice else {
            throw DevicesSettingsError.creatingDeviceMissingDependencies
        }

        _ = try await coreDevicesManager.create(with: name, runtime: runtime, device: supportedDevice)

        analyticsService.track(
            eventName: .deviceCreated,
            additionals: [
                "device_name": supportedDevice.name,
                "device_os": runtime.operatingSystem.rawValue,
                "runtime_version": runtime.name,
            ],
        )

        return EmptyStateViewModel.info(
            with: "Scene.DevicesSettings.CreateDeviceSuccess.Title",
            description: "Scene.DevicesSettings.CreateDeviceSuccess.Description",
            icon: .image(.success, size: 54),
        )
    }

    func removeDevice(with id: DevicesSettingsModels.DeviceItemViewModel.ID) async throws {
        guard let device = devices.first(where: { $0.id == id }) else {
            throw DevicesSettingsError.deviceNotFound
        }

        try await coreDevicesManager.remove(device)
    }

    func bootDevice(with id: DevicesSettingsModels.DeviceItemViewModel.ID) async throws {
        guard let device = devices.first(where: { $0.id == id }) else {
            throw DevicesSettingsError.deviceNotFound
        }

        try await coreDevicesManager.boot(device)
    }

    func shutdownDevice(with id: DevicesSettingsModels.DeviceItemViewModel.ID) async throws {
        guard let device = devices.first(where: { $0.id == id }) else {
            throw DevicesSettingsError.deviceNotFound
        }

        try await coreDevicesManager.shutdown(device)
    }

    func checkConnection(with id: DevicesSettingsModels.DeviceItemViewModel.ID) async throws
        -> DevicesSettingsModels.DeviceItemViewModel {
        guard let device = devices.first(where: { $0.id == id }) else {
            throw DevicesSettingsError.deviceNotFound
        }

        if device.operatingSystem == .macos {
            try await coreDevicesManager.boot(device)
        }

        let status = try await coreDevicesManager.loadDeviceStatus(for: device)

        return makeViewModel(for: device, status: status)
    }

    func downloadRuntime(for system: OperatingSystemType) async throws {
        try await coreRuntimesManager.installRuntime(for: system)
    }

    func loadPermissions() async -> [DevicesSettingsModels.PermissionViewModel] {
        let missing = await coreDevicesManager.loadMissingMacOSPermissions()

        return MacOSPermission.allCases.map { makePermissionViewModel(for: $0, isGranted: !missing.contains($0)) }
    }

    func requestPermission(with id: DevicesSettingsModels.PermissionViewModel.ID) async {
        if let permission = MacOSPermission(rawValue: id) {
            await coreDevicesManager.requestMacOSPermission(permission)
        }
    }
}

// MARK: - Private Methods

private extension DevicesSettingsPresenter {
    func makeViewModel(for device: Device, status: DeviceStatusType) -> DevicesSettingsModels.DeviceItemViewModel {
        DevicesSettingsModels.DeviceItemViewModel(
            id: device.id,
            name: device.name,
            status: status,
            details: device.operatingSystem.displayName,
            icon: device.operatingSystem.icon,
            section: section(for: device),
            showsPermissions: device.operatingSystem == .macos,
        )
    }

    func makePermissionViewModel(for permission: MacOSPermission, isGranted: Bool)
        -> DevicesSettingsModels.PermissionViewModel {
        DevicesSettingsModels.PermissionViewModel(
            id: permission.rawValue,
            title: permission.title,
            isGranted: isGranted,
            icon: isGranted ? .permissionGranted : .permissionMissing,
            settingsURL: settingsURL(for: permission),
        )
    }

    func settingsURL(for permission: MacOSPermission) -> URL? {
        let pane = switch permission {
        case .screenRecording: "Privacy_ScreenCapture"
        case .accessibility: "Privacy_Accessibility"
        }

        return URL(string: "x-apple.systempreferences:com.apple.preference.security?\(pane)")
    }

    func section(for device: Device) -> DevicesSettingsModels.DeviceSection {
        switch device.kind {
        case .physical: .devices
        case .virtual: device.operatingSystem == .android ? .emulators : .simulators
        }
    }
}
