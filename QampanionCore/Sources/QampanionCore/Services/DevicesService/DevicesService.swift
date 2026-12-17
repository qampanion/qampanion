//
//  DevicesService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Mockable

@Mockable
protocol DevicesServicing: Sendable {
    func loadDevices() async throws -> [Device]
    func loadStatus(for device: Device) async throws -> DeviceStatus

    func create(name: String, runtime: DeviceRuntime, device: DeviceRuntime.SupportedDevice) async throws -> Device
    func remove(_ device: Device) async throws

    func boot(_ device: Device) async throws
    func shutdown(_ device: Device) async throws

    func takeSnapshot(from device: Device) async throws -> SnapshotData
    func streamSnapshots(from device: Device, framesPerSecond: Int) -> AsyncThrowingStream<SnapshotData, Error>
    func perform(_ action: Action, device: Device, environments: [ProjectEnvironment]) async throws
    /// Returns the UI hierarchy with sizes and positions in screen pixels.
    func loadUIHierarchy(from device: Device) async throws -> [UIElement]
}

enum DevicesServiceError: ServiceError, Sendable {
    case deviceNotFound
    case bundleNotFound
    case bootFailed
    case shutdownFailed
    case launchFailed
    case installFailed
    case uninstallFailed
    case loadScreenshotImageFailed
    case missingBundleInformation(BundleAdditionalInfoKeys)
    case createFailed
    case deleteFailed
    case physicalDeviceNotReady(String)
    case unsupportedOnPhysicalDevice
    case elementNotFound(String)

    // MARK: Computed Properties

    var errorMessage: String {
        switch self {
        case .deviceNotFound:
            localized("Devices.Error.DeviceNotFound")
        case .bundleNotFound:
            localized("Devices.Error.BundleNotFound")
        case .bootFailed:
            localized("Devices.Error.BootFailed")
        case .shutdownFailed:
            localized("Devices.Error.ShutdownFailed")
        case .launchFailed:
            localized("Devices.Error.LaunchFailed")
        case .installFailed:
            localized("Devices.Error.InstallFailed")
        case .uninstallFailed:
            localized("Devices.Error.UninstallFailed")
        case .loadScreenshotImageFailed:
            localized("Devices.Error.LoadScreenshotImageFailed")
        case let .missingBundleInformation(key):
            localized("Devices.Error.MissingBundleInformation_\(key.rawValue)")
        case .createFailed:
            localized("Devices.Error.CreateFailed")
        case .deleteFailed:
            localized("Devices.Error.DeleteFailed")
        case let .physicalDeviceNotReady(reason):
            localized("Devices.Error.PhysicalDeviceNotReady_\(reason)")
        case .unsupportedOnPhysicalDevice:
            localized("Devices.Error.UnsupportedOnPhysicalDevice")
        case let .elementNotFound(description):
            localized("Devices.Error.ElementNotFound_\(description)")
        }
    }

    var underlyingError: Error? {
        nil
    }
}

// MARK: - DevicesServicing + UI Hierarchy

extension DevicesServicing {
    /// Returns the point to tap for the element that matches the selector.
    ///
    /// The function loads the UI hierarchy up to `attempts` times and waits `interval` between the attempts.
    /// A cancellation of the task stops the waiting.
    ///
    /// - Parameters:
    ///   - selector: The selector of the element.
    ///   - device: The device to load the UI hierarchy from.
    ///   - attempts: The number of times to load the UI hierarchy.
    ///   - interval: The time to wait between two attempts.
    /// - Returns: The center of the element in screen pixels.
    /// - Throws: `DevicesServiceError.elementNotFound` when no element matches, or the loading error.
    func tapPoint(
        for selector: ElementSelector,
        on device: Device,
        attempts: Int = 3,
        interval: Duration = .seconds(5),
    ) async throws -> Point {
        for attempt in 1...max(attempts, 1) {
            let elements = try await loadUIHierarchy(from: device)

            if let point = selector.tapPoint(in: elements) {
                return point
            }

            if attempt < attempts {
                try await Task.sleep(for: interval)
            }
        }

        throw DevicesServiceError.elementNotFound(selector.summary)
    }
}
