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
    case elementStillVisible(String)
    /// Lists the permissions that This Mac still needs.
    case macOSPermissionsMissing([MacOSPermission])
    /// Reports that the app under test or its window is not ready for the action. The text tells the user what to do.
    case macOSTargetNotReady(String)
    /// Reports that a system call of macOS failed, for example screen capture, Accessibility or an input event.
    case macOSSystemCallFailed(String)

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
        case let .elementStillVisible(description):
            localized("Devices.Error.ElementStillVisible_\(description)")
        case let .macOSPermissionsMissing(permissions):
            localized("Devices.Error.MacOSPermissionsMissing_\(permissions.map(\.title).joined(separator: ", "))")
        case let .macOSTargetNotReady(details), let .macOSSystemCallFailed(details):
            details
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
        let point = try await poll(on: device, attempts: attempts, interval: interval) {
            selector.tapPoint(in: $0)
        }

        guard let point else {
            throw DevicesServiceError.elementNotFound(selector.summary)
        }

        return point
    }

    /// Checks that an element that matches the selector is visible.
    ///
    /// The function polls the UI hierarchy in the same way as `tapPoint(for:on:attempts:interval:)`.
    ///
    /// - Throws: `DevicesServiceError.elementNotFound` when no element matches after all attempts,
    ///   or the loading error.
    func assertVisible(
        _ selector: ElementSelector,
        on device: Device,
        attempts: Int = 3,
        interval: Duration = .seconds(5),
    ) async throws {
        _ = try await tapPoint(for: selector, on: device, attempts: attempts, interval: interval)
    }

    /// Checks that no element that matches the selector is visible.
    ///
    /// The function passes at the first read of the UI hierarchy where no element matches.
    ///
    /// - Throws: `DevicesServiceError.elementStillVisible` when an element matches in all attempts,
    ///   or the loading error.
    func assertNotVisible(
        _ selector: ElementSelector,
        on device: Device,
        attempts: Int = 3,
        interval: Duration = .seconds(5),
    ) async throws {
        let isAbsent = try await poll(on: device, attempts: attempts, interval: interval) {
            selector.tapPoint(in: $0) == nil ? true : nil
        }

        guard isAbsent != nil else {
            throw DevicesServiceError.elementStillVisible(selector.summary)
        }
    }
}

// MARK: - Private Methods

private extension DevicesServicing {
    func poll<Result>(
        on device: Device,
        attempts: Int,
        interval: Duration,
        find: ([UIElement]) -> Result?,
    ) async throws -> Result? {
        for attempt in 1...max(attempts, 1) {
            let elements = try await loadUIHierarchy(from: device)

            if let result = find(elements) {
                return result
            }

            if attempt < attempts {
                try await Task.sleep(for: interval)
            }
        }

        return nil
    }
}
