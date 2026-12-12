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
        }
    }

    var underlyingError: Error? {
        nil
    }
}
