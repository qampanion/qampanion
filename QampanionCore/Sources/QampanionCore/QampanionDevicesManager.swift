//
//  QampanionDevicesManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Logging

/// Manages iOS simulators, Android emulators, physical iOS and Android devices, and This Mac.
public protocol QampanionDevicesManaging: Actor, Sendable {
    /// Returns all available devices across every supported operating system.
    func loadDevices() async -> [Device]

    /// Returns devices for the specified operating system.
    func loadDevices(for operatingSystem: OperatingSystem) async throws(QampanionDevicesManagerError) -> [Device]

    /// Returns the current runtime status of the device.
    func loadDeviceStatus(for device: Device) async throws(QampanionDevicesManagerError) -> DeviceStatus

    /// Creates a new simulator or emulator.
    func create(
        with name: String,
        runtime: DeviceRuntime,
        device: DeviceRuntime.SupportedDevice,
    ) async throws(QampanionDevicesManagerError) -> Device

    /// Removes the device.
    func remove(_ device: Device) async throws(QampanionDevicesManagerError)

    /// Starts the device.
    func boot(_ device: Device) async throws(QampanionDevicesManagerError)

    /// Stops the device.
    func shutdown(_ device: Device) async throws(QampanionDevicesManagerError)

    /// Captures a screenshot from a booted device.
    func takeSnapshot(from device: Device) async throws(QampanionDevicesManagerError) -> SnapshotData

    /// Captures a screenshot without checking whether the device is booted.
    func takeUnsafeSnapshot(from device: Device) async throws(QampanionDevicesManagerError) -> SnapshotData

    /// Streams screenshots from a device. Cancelling the stream consumer stops the capture.
    func streamSnapshots(from device: Device, framesPerSecond: Int) -> AsyncThrowingStream<SnapshotData, Error>

    /// Returns the on-screen UI hierarchy with coordinates scaled to the device display.
    func loadUIHierarchy(from device: Device) async throws(QampanionDevicesManagerError) -> [UIElement]

    /// Performs a test action on the device.
    func perform(_ action: Action, on device: Device, environments: [ProjectEnvironment])
        async throws(QampanionDevicesManagerError)

    /// Returns the macOS permissions that This Mac still needs. Shows no system prompt.
    func loadMissingMacOSPermissions() -> [MacOSPermission]

    /// Shows the system prompt for one macOS permission. Shows no prompt for the other permissions.
    func requestMacOSPermission(_ permission: MacOSPermission) async
}

/// Describes errors of the devices manager.
public enum QampanionDevicesManagerError: ServiceError {
    case internalError(Error)
    case deviceNotBooted

    // MARK: Computed Properties

    public var errorMessage: String {
        switch self {
        case let .internalError(error):
            error.localizedDescription
        case .deviceNotBooted:
            localized("Devices.Error.DeviceNotBooted")
        }
    }

    public var underlyingError: Error? {
        if case let .internalError(error) = self {
            return error
        }
        return nil
    }
}

final actor QampanionDevicesManager: QampanionDevicesManaging {
    // MARK: Properties

    private let appleDevicesService: DevicesServicing
    private let androidDevicesService: DevicesServicing
    private let macOSDevicesService: DevicesServicing
    private let macOSPermissionsService: MacOSPermissionsServicing

    private let logger: Logger = Logger(QampanionDevicesManager.self)

    // MARK: Lifecycle

    init(
        appleDevicesService: DevicesServicing,
        androidDevicesService: DevicesServicing,
        macOSDevicesService: DevicesServicing,
        macOSPermissionsService: MacOSPermissionsServicing,
    ) {
        self.appleDevicesService = appleDevicesService
        self.androidDevicesService = androidDevicesService
        self.macOSDevicesService = macOSDevicesService
        self.macOSPermissionsService = macOSPermissionsService
    }

    // MARK: Functions

    func loadDevices() async -> [Device] {
        logger.info("Loading devices for all operating systems")

        var devices: [Device] = []

        let services = [
            ("Apple", appleDevicesService),
            ("Android", androidDevicesService),
            ("macOS", macOSDevicesService),
        ]

        for (platform, service) in services {
            do {
                let platformDevices = try await service.loadDevices()
                devices += platformDevices
                logger.info("Loaded \(platform) devices: \(platformDevices.count)")
            } catch {
                logger.error("Failed to load \(platform) devices: \(error)")
            }
        }

        return devices
    }

    func loadDevices(for operatingSystem: OperatingSystem) async throws(QampanionDevicesManagerError) -> [Device] {
        logger.info("Loading devices for OS: \(operatingSystem.rawValue)")

        do {
            let devices = try await devicesService(for: operatingSystem).loadDevices().filter {
                $0.operatingSystem == operatingSystem
            }

            logger.info("Loaded \(devices.count) devices for \(operatingSystem.rawValue)")

            return devices
        } catch {
            logger.error("Failed to load devices for \(operatingSystem.rawValue): \(error)")
            throw QampanionDevicesManagerError.internalError(error)
        }
    }

    func loadDeviceStatus(for device: Device) async throws(QampanionDevicesManagerError) -> DeviceStatus {
        logger.info("Loading status for device: \(device.name)")

        do {
            return try await devicesService(for: device.operatingSystem).loadStatus(for: device)
        } catch {
            logger.error("Failed to load status for device \(device.name): \(error.localizedDescription)")
            throw QampanionDevicesManagerError.internalError(error)
        }
    }

    func create(
        with name: String,
        runtime: DeviceRuntime,
        device: DeviceRuntime.SupportedDevice,
    ) async throws(QampanionDevicesManagerError) -> Device {
        logger.info("Creating device with name \(name) for OS \(runtime.operatingSystem.rawValue)")

        do {
            let newDevice = try await devicesService(for: runtime.operatingSystem)
                .create(name: name, runtime: runtime, device: device)

            logger.info("Device created successfully: \(newDevice.name)")

            return newDevice
        } catch {
            logger.error("Failed to create device \(name): \(error.localizedDescription)")
            throw QampanionDevicesManagerError.internalError(error)
        }
    }

    func remove(_ device: Device) async throws(QampanionDevicesManagerError) {
        logger.info("Deleting device: \(device.name)")

        do {
            try await devicesService(for: device.operatingSystem).remove(device)

            logger.info("Device deleted successfully: \(device.name)")
        } catch {
            logger.error("Failed to delete device \(device.name): \(error.localizedDescription)")
            throw QampanionDevicesManagerError.internalError(error)
        }
    }

    func boot(_ device: Device) async throws(QampanionDevicesManagerError) {
        logger.info("Booting device: \(device.name)")

        do {
            try await devicesService(for: device.operatingSystem).boot(device)

            logger.info("Device booted successfully: \(device.name)")
        } catch {
            logger.error("Failed to boot device \(device.name): \(error.localizedDescription)")
            throw QampanionDevicesManagerError.internalError(error)
        }
    }

    func shutdown(_ device: Device) async throws(QampanionDevicesManagerError) {
        logger.info("Shutdown device: \(device.name)")

        do {
            try await devicesService(for: device.operatingSystem).shutdown(device)

            logger.info("Device shutdown successfully: \(device.name)")
        } catch {
            logger.error("Failed to shutdown device \(device.name): \(error.localizedDescription)")
            throw QampanionDevicesManagerError.internalError(error)
        }
    }

    func takeSnapshot(from device: Device) async throws(QampanionDevicesManagerError) -> SnapshotData {
        logger.info("Taking snapshot from device: \(device.name)")

        do {
            let service = devicesService(for: device.operatingSystem)
            let status = try await service.loadStatus(for: device)

            // This Mac is not booted only while a permission is missing. The service reports the missing permissions.
            guard status == .booted || device.operatingSystem == .macos else {
                logger.error("Device \(device.name) is not booted")
                throw QampanionDevicesManagerError.deviceNotBooted
            }

            let snapshotData = try await service.takeSnapshot(from: device)

            logger.info("Snapshot taken successfully from device: \(device.name)")

            return snapshotData
        } catch {
            logger.error("Failed to take snapshot from \(device.name): \(error.localizedDescription)")
            throw QampanionDevicesManagerError.internalError(error)
        }
    }

    func takeUnsafeSnapshot(from device: Device) async throws(QampanionDevicesManagerError) -> SnapshotData {
        logger.info("Taking snapshot from device: \(device.name)")

        do {
            let snapshotData = try await devicesService(for: device.operatingSystem).takeSnapshot(from: device)

            logger.info("Unsafe taken successfully from device: \(device.name)")

            return snapshotData
        } catch {
            logger.error("Failed to take snapshot from \(device.name): \(error.localizedDescription)")
            throw QampanionDevicesManagerError.internalError(error)
        }
    }

    func streamSnapshots(from device: Device, framesPerSecond: Int) -> AsyncThrowingStream<SnapshotData, Error> {
        logger.info("Streaming snapshots from device: \(device.name)")

        return devicesService(for: device.operatingSystem)
            .streamSnapshots(from: device, framesPerSecond: framesPerSecond)
    }

    func loadUIHierarchy(from device: Device) async throws(QampanionDevicesManagerError) -> [UIElement] {
        logger.info("Getting UI hierarchy from device: \(device.name)")

        do {
            let elements = try await devicesService(for: device.operatingSystem).loadUIHierarchy(from: device)

            logger.info("Got \(elements.count) UI elements from device: \(device.name)")

            return elements
        } catch {
            logger.error("Failed to get UI hierarchy from \(device.name): \(error.localizedDescription)")
            throw QampanionDevicesManagerError.internalError(error)
        }
    }

    func perform(_ action: Action, on device: Device, environments: [ProjectEnvironment])
        async throws(QampanionDevicesManagerError) {
        logger.info("Performing action '\(action.type.description)' on device: \(device.name)")

        do {
            try await devicesService(for: device.operatingSystem)
                .perform(action, device: device, environments: environments)

            logger.info("Action performed successfully on device: \(device.name)")
        } catch {
            logger.error("Failed to perform action on \(device.name): \(error.localizedDescription)")
            throw QampanionDevicesManagerError.internalError(error)
        }
    }

    func loadMissingMacOSPermissions() -> [MacOSPermission] {
        macOSPermissionsService.loadMissingPermissions()
    }

    func requestMacOSPermission(_ permission: MacOSPermission) async {
        logger.info("Requesting macOS permission: \(permission.rawValue)")
        await macOSPermissionsService.request(permission)
    }
}

// MARK: - Private Methods

private extension QampanionDevicesManager {
    func devicesService(for operatingSystem: OperatingSystem) -> DevicesServicing {
        switch operatingSystem {
        case .ios, .watchos:
            appleDevicesService
        case .android:
            androidDevicesService
        case .macos:
            macOSDevicesService
        }
    }
}
