//
//  AndroidDevicesService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import CoreGraphics
import CoreImage
import CryptoKit
import Foundation
import Logging

struct AndroidDevicesService: DevicesServicing {
    // MARK: Properties

    private let logger: Logger = Logger(AndroidDevicesService.self)
    private let processService: ProcessServicing
    private let directoryProvider: DirectoryProviding
    private let fileStorageService: FileStorageServicing

    private let pollingFramesPerSecond: Int = 2

    // MARK: Lifecycle

    init(
        processService: ProcessServicing,
        directoryProvider: DirectoryProviding,
        fileStorageService: FileStorageServicing,
    ) {
        self.processService = processService
        self.directoryProvider = directoryProvider
        self.fileStorageService = fileStorageService
    }

    // MARK: Functions

    func loadDevices() async throws -> [Device] {
        async let avdListOutput = processService.perform(.emulator, with: ["-list-avds"])
        async let adbOutput = processService.perform(.adb, with: ["devices"])

        let avdNames =
            try await avdListOutput
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }

        let adbDevicesOutput = try await adbOutput
        let runningEmulators = parseRunningEmulators(from: adbDevicesOutput)

        let avdNameToSerial: [String: String] = try await withThrowingTaskGroup(of: (String, String)?.self) { group in
            for emulator in runningEmulators {
                group.addTask {
                    let avdArguments = ["-s", emulator, "shell", "getprop", "ro.boot.qemu.avd_name"]
                    let avdName = try? await self.processService.perform(.adb, with: avdArguments)

                    guard let name = avdName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else {
                        return nil
                    }

                    return (name, emulator)
                }
            }

            var result: [String: String] = [:]

            for try await pair in group {
                if let (name, serial) = pair {
                    result[name] = serial
                }
            }

            return result
        }

        let emulators = avdNames.map { avdName in
            let status: DeviceStatus = avdNameToSerial[avdName] != nil ? .booted : .shutdown
            return Device(
                id: avdName,
                name: avdName,
                operatingSystem: .android,
                status: status,
                kind: .virtual,
                parameters: Device.Parameters(scaleFactor: 2),
            )
        }

        let physicalDevices = await loadPhysicalDevices(from: adbDevicesOutput)

        return emulators + physicalDevices
    }

    func loadStatus(for device: Device) async throws -> DeviceStatus {
        switch device.kind {
        case .virtual:
            let devices = try await loadDevices()

            guard let device = devices.first(where: { $0.name == device.name }) else {
                throw DevicesServiceError.deviceNotFound
            }

            return device.status
        case .physical:
            let adbOutput = try await processService.perform(.adb, with: ["devices"])
            let state = parsePhysicalDevices(from: adbOutput).first { $0.serial == device.id }?.state

            guard state == "device" else {
                logger.info("Physical device \(device.id) is not ready. adb state: \(state ?? "not connected")")
                throw DevicesServiceError.physicalDeviceNotReady(physicalDeviceNotReadyReason(for: state))
            }

            return .booted
        }
    }

    func create(name: String, runtime: DeviceRuntime, device: DeviceRuntime.SupportedDevice) async throws -> Device {
        let arguments = ["create", "avd", "-n", name, "-k", runtime.id, "--device", device.id]
        let output = try await processService.perform(.avdmanager, with: arguments)
        let lowercasedOutput = output.lowercased()

        if lowercasedOutput.contains("error") || lowercasedOutput.contains("failed") {
            throw DevicesServiceError.createFailed
        }

        let devices = try await loadDevices()
        guard let device = devices.first(where: { $0.name == name }) else {
            throw DevicesServiceError.createFailed
        }

        return device
    }

    func remove(_ device: Device) async throws {
        switch device.kind {
        case .virtual:
            let output = try await processService.perform(.avdmanager, with: ["delete", "avd", "-n", device.name])
            let lowercasedOutput = output.lowercased()

            if lowercasedOutput.contains("error") || lowercasedOutput.contains("failed") {
                throw DevicesServiceError.deleteFailed
            }
        case .physical:
            throw DevicesServiceError.unsupportedOnPhysicalDevice
        }
    }

    func boot(_ device: Device) async throws {
        switch device.kind {
        case .virtual:
            Task.detached(priority: .utility) {
                try await processService.perform(.emulator, with: ["-avd", device.id])
            }

            for _ in 0..<24 {
                guard let emulatorID = try? await loadEmulatorID(for: device),
                      await isBootCompleted(emulatorID: emulatorID)
                else {
                    try await Task.sleep(for: .seconds(5))
                    continue
                }

                // Give the emulator a few seconds to finish launching
                try await Task.sleep(for: .seconds(5))

                // Warm up the UI automation pipeline right after boot: the first uiautomator
                // dump on a freshly booted emulator can fail while the system is still settling;
                // running one dump here absorbs the transient failure so subsequent actions
                // do not hit it.
                do {
                    _ = try await loadUIHierarchy(from: device)
                } catch {
                    logger.error("UI automation warm-up failed for device \(device.id): \(error.localizedDescription)")
                }

                return
            }

            throw DevicesServiceError.bootFailed
        case .physical:
            throw DevicesServiceError.unsupportedOnPhysicalDevice
        }
    }

    func shutdown(_ device: Device) async throws {
        switch device.kind {
        case .virtual:
            let emulatorID = try await loadEmulatorID(for: device)
            let output = try await processService.perform(.adb, with: ["-s", emulatorID, "emu", "kill"])
            let lowercasedOutput = output.lowercased()

            if lowercasedOutput.contains("error") || lowercasedOutput.contains("failed") {
                throw DevicesServiceError.shutdownFailed
            }
        case .physical:
            throw DevicesServiceError.unsupportedOnPhysicalDevice
        }
    }

    func takeSnapshot(from device: Device) async throws -> SnapshotData {
        let snapshotID = UUID()
        let serial = try await loadSerial(for: device)
        let devicePath = "/sdcard/tmp_\(snapshotID).png"
        let snapshotURL = directoryProvider.cacheDirectoryURL.appendingPathComponent("\(snapshotID).png")
        defer { try? FileManager.default.removeItem(at: snapshotURL) }

        try await processService.perform(.adb, with: ["-s", serial, "shell", "screencap", "-p", devicePath])
        try await processService.perform(.adb, with: ["-s", serial, "pull", devicePath, snapshotURL.path()])
        try? await processService.perform(.adb, with: ["-s", serial, "shell", "rm", devicePath])

        let screenshotData = try Data(contentsOf: snapshotURL)

        guard let ciImage = CIImage(data: screenshotData) else {
            throw DevicesServiceError.loadScreenshotImageFailed
        }

        let resizedCGImage = try resizeImage(ciImage, scale: CGFloat(device.parameters.scaleFactor))
        let screenshotSize = ciImage.extent.size

        guard let resizedImageData = resizedCGImage.data else {
            throw DevicesServiceError.loadScreenshotImageFailed
        }

        return SnapshotData(
            data: resizedImageData,
            size: screenshotSize,
            operatingSystem: .android,
            createdDate: .now,
        )
    }

    func streamSnapshots(from device: Device, framesPerSecond: Int) -> AsyncThrowingStream<SnapshotData, Error> {
        AsyncThrowingStream(snapshotsProducer: { continuation in
            let serial: String = try await loadSerial(for: device)

            try await continuation.yieldSnapshots(framesPerSecond: pollingFramesPerSecond) {
                let screenshotData: Data = try await processService.performData(
                    .adb, with: ["-s", serial, "exec-out", "screencap", "-p"],
                )

                guard let screenshotSize = screenshotData.imagePixelSize else {
                    throw DevicesServiceError.loadScreenshotImageFailed
                }

                return SnapshotData(
                    data: screenshotData,
                    size: screenshotSize,
                    operatingSystem: .android,
                    createdDate: .now,
                )
            }
        })
    }

    func perform(_ action: Action, device: Device, environments: [ProjectEnvironment]) async throws {
        let serial = try await loadSerial(for: device)
        let arguments: [String]

        switch action.type {
        case let .tap(point):
            arguments = tapArguments(at: point, serial: serial)
        case let .tapElement(selector):
            arguments = try await tapArguments(at: tapPoint(for: selector, on: device), serial: serial)
        case let .longPress(point, duration):
            arguments = longPressArguments(at: point, holdingFor: duration, serial: serial)
        case let .longPressElement(selector, duration):
            arguments = try await longPressArguments(
                at: tapPoint(for: selector, on: device),
                holdingFor: duration,
                serial: serial,
            )
        case let .swipe(from, to):
            arguments = ["-s", serial, "shell", "input", "swipe", "\(from.x)", "\(from.y)", "\(to.x)", "\(to.y)"]
        case let .type(string):
            let resolvedString = string.substituting(environments: environments)
            // The device shell parses the arguments again, so the text goes in single quotes
            let escapedString = resolvedString
                .replacingOccurrences(of: " ", with: "%s")
                .replacingOccurrences(of: "'", with: "'\\''")
            arguments = ["-s", serial, "shell", "input", "text", "'\(escapedString)'"]
        case let .wait(duration):
            try await Task.sleep(for: .seconds(duration.seconds))
            return
        case let .assertVisible(selector):
            try await assertVisible(selector, on: device)
            return
        case let .assertNotVisible(selector):
            try await assertNotVisible(selector, on: device)
            return
        }

        do {
            try await processService.perform(.adb, with: arguments)
        } catch where Task.isCancelled {
            throw CancellationError()
        } catch {
            // Retry once after a delay: adb input can transiently fail on a freshly
            // booted emulator or after a brief reconnect; the second attempt usually succeeds.
            logger.error("ADB action \(arguments) failed: \(error.localizedDescription). Retrying in 1 second")
            try await Task.sleep(for: .seconds(1))
            try await processService.perform(.adb, with: arguments)
        }
    }

    func loadUIHierarchy(from device: Device) async throws -> [UIElement] {
        let dumpID = UUID()
        let serial = try await loadSerial(for: device)
        let devicePath = "/sdcard/window_dump_\(dumpID).xml"
        let localURL = directoryProvider.cacheDirectoryURL.appendingPathComponent("window_dump_\(dumpID).xml")

        try await processService.perform(.adb, with: ["-s", serial, "shell", "uiautomator", "dump", devicePath])
        try await processService.perform(.adb, with: ["-s", serial, "pull", devicePath, localURL.path()])
        try? await processService.perform(.adb, with: ["-s", serial, "shell", "rm", devicePath])

        let xmlData = try Data(contentsOf: localURL)
        try? FileManager.default.removeItem(at: localURL)

        return parseUIHierarchy(from: xmlData)
    }
}

// MARK: - Private Methods

private extension AndroidDevicesService {
    func tapArguments(at point: Point, serial: String) -> [String] {
        ["-s", serial, "shell", "input", "tap", "\(point.x)", "\(point.y)"]
    }

    /// Returns the arguments for a swipe from and to the same point. The swipe duration sets the hold time.
    func longPressArguments(at point: Point, holdingFor duration: ActionDuration, serial: String) -> [String] {
        let milliseconds = Int((duration.seconds * 1000).rounded())
        return [
            "-s", serial, "shell", "input", "swipe",
            "\(point.x)", "\(point.y)", "\(point.x)", "\(point.y)", "\(milliseconds)",
        ]
    }

    func loadSerial(for device: Device) async throws -> String {
        switch device.kind {
        case .virtual:
            try await loadEmulatorID(for: device)
        case .physical:
            device.id
        }
    }

    func loadPhysicalDevices(from adbOutput: String) async -> [Device] {
        let entries = parsePhysicalDevices(from: adbOutput)

        let models: [String: String] = await withTaskGroup(of: (String, String)?.self) { group in
            for entry in entries where entry.state == "device" {
                group.addTask {
                    let output = try? await self.processService.perform(
                        .adb, with: ["-s", entry.serial, "shell", "getprop", "ro.product.model"],
                    )

                    guard let model = output?.trimmingCharacters(in: .whitespacesAndNewlines), !model.isEmpty else {
                        return nil
                    }

                    return (entry.serial, model)
                }
            }

            var result: [String: String] = [:]

            for await pair in group {
                if let (serial, model) = pair {
                    result[serial] = model
                }
            }

            return result
        }

        return entries.map { entry in
            Device(
                id: entry.serial,
                name: models[entry.serial] ?? entry.serial,
                operatingSystem: .android,
                status: entry.state == "device" ? .booted : .shutdown,
                kind: .physical,
                parameters: Device.Parameters(scaleFactor: 2),
            )
        }
    }

    func parsePhysicalDevices(from output: String) -> [(serial: String, state: String)] {
        output
            .components(separatedBy: .newlines)
            .filter { $0.contains("\t") }
            .compactMap { line in
                let columns = line.components(separatedBy: "\t")
                let serial = columns[0].trimmingCharacters(in: .whitespaces)

                guard columns.count > 1, !serial.isEmpty, !serial.hasPrefix("emulator-") else {
                    return nil
                }

                return (serial, columns[1].trimmingCharacters(in: .whitespacesAndNewlines))
            }
    }

    func physicalDeviceNotReadyReason(for state: String?) -> String {
        switch state {
        case "unauthorized":
            localized("Devices.Error.AndroidDeviceUnauthorized")
        case "offline":
            localized("Devices.Error.AndroidDeviceOffline")
        case nil:
            localized("Devices.Error.AndroidDeviceNotConnected")
        case let state? where state.hasPrefix("no permissions"):
            localized("Devices.Error.AndroidDeviceNoPermissions")
        case let state?:
            localized("Devices.Error.AndroidDeviceState_\(state)")
        }
    }

    func loadEmulatorID(for device: Device) async throws -> String {
        let adbOutput = try await processService.perform(.adb, with: ["devices"])
        let runningSerials = parseRunningEmulators(from: adbOutput)

        for serial in runningSerials {
            let avdName = try? await processService.perform(
                .adb, with: ["-s", serial, "shell", "getprop", "ro.boot.qemu.avd_name"],
            )
            if avdName?.trimmingCharacters(in: .whitespacesAndNewlines) == device.name {
                return serial
            }
        }

        throw DevicesServiceError.deviceNotFound
    }

    func isBootCompleted(emulatorID: String) async -> Bool {
        do {
            let bootCompleted = try await processService.perform(
                .adb, with: ["-s", emulatorID, "shell", "getprop", "sys.boot_completed"],
            )
            guard bootCompleted.trimmingCharacters(in: .whitespacesAndNewlines) == "1" else {
                return false
            }

            _ = try await processService.perform(.adb, with: ["-s", emulatorID, "shell", "pm", "path", "android"])

            return true
        } catch {
            return false
        }
    }

    func parseRunningEmulators(from output: String) -> [String] {
        output
            .components(separatedBy: .newlines)
            .filter { $0.contains("emulator") && $0.contains("\tdevice") }
            .compactMap { $0.components(separatedBy: "\t").first?.trimmingCharacters(in: .whitespaces) }
    }

    func parseUIHierarchy(from data: Data) -> [UIElement] {
        let delegate = UIHierarchyXMLParser()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.parse()
        return delegate.elements
    }

    func resizeImage(_ image: CIImage, scale: CGFloat) throws -> CGImage {
        let scaleTransform = CGAffineTransform(scaleX: 1.0 / scale, y: 1.0 / scale)
        let scaledImage = image.transformed(by: scaleTransform)

        let context = CIContext()

        guard let cgImage = context.createCGImage(scaledImage, from: scaledImage.extent) else {
            throw DevicesServiceError.loadScreenshotImageFailed
        }

        return cgImage
    }
}

// MARK: - UIHierarchyXMLParser

private final class UIHierarchyXMLParser: NSObject, XMLParserDelegate {
    // MARK: Properties

    var elements: [UIElement] = []

    // MARK: Functions

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName: String?,
        attributes: [String: String],
    ) {
        guard elementName == "node",
              let boundsStr = attributes["bounds"],
              let (x, y, width, height) = parseBounds(boundsStr)
        else { return }

        let className = attributes["class"] ?? ""
        let text = attributes["text"] ?? ""
        let contentDesc = attributes["content-desc"] ?? ""

        let typeName = className.components(separatedBy: ".").last ?? className
        let name = text.isEmpty ? contentDesc : text
        let elementDescription = contentDesc.isEmpty ? typeName : contentDesc

        elements.append(
            UIElement(
                x: x,
                y: y,
                width: width,
                height: height,
                type: typeName,
                name: name,
                elementDescription: elementDescription,
                identifier: attributes["resource-id"] ?? "",
            )
        )
    }

    private func parseBounds(_ bounds: String) -> (Double, Double, Double, Double)? {
        let nums =
            bounds
                .replacingOccurrences(of: "[", with: " ")
                .replacingOccurrences(of: "]", with: " ")
                .replacingOccurrences(of: ",", with: " ")
                .split(separator: " ")
                .compactMap { Double($0) }

        guard nums.count == 4 else { return nil }
        return (nums[0], nums[1], nums[2] - nums[0], nums[3] - nums[1])
    }
}
