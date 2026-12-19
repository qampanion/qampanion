//
//  AppleDevicesService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import CoreGraphics
import CoreImage
import CryptoKit
import Logging

struct AppleDevicesService: DevicesServicing {
    // MARK: Static Properties

    private static let processTimeout: Duration = .seconds(30)

    // MARK: Properties

    private let logger: Logger = Logger(AppleDevicesService.self)
    private let processService: ProcessServicing
    private let directoryProvider: DirectoryProviding
    private let fileStorageService: FileStorageServicing
    private let decoder: JSONDecoder

    private let streamQuality: Int = 70
    private let pollingFramesPerSecond: Int = 2

    // MARK: Lifecycle

    init(
        processService: ProcessServicing,
        directoryProvider: DirectoryProviding,
        fileStorageService: FileStorageServicing,
        decoder: JSONDecoder = JSONDecoder.qampanion,
    ) {
        self.processService = processService
        self.directoryProvider = directoryProvider
        self.fileStorageService = fileStorageService
        self.decoder = decoder
    }

    // MARK: Functions

    func loadDevices() async throws -> [Device] {
        let output = try await processService.perform(
            .axe,
            with: ["list-simulators"],
            timeout: Self.processTimeout,
        )
        let physicalOutput = try await processService.perform(
            .axe,
            with: ["--output", "json", "list-devices"],
            timeout: Self.processTimeout,
        )

        let simulators = parseDevices(from: output)
        let physicalDevices = try parsePhysicalDevices(from: physicalOutput)

        return simulators + physicalDevices
    }

    func loadStatus(for device: Device) async throws -> DeviceStatus {
        switch device.kind {
        case .virtual:
            let arguments = ["list-simulators"]
            let output = try await processService.perform(.axe, with: arguments)
            let devices = parseDevices(from: output)

            guard let device = devices.first(where: { $0.id == device.id }) else {
                throw DevicesServiceError.deviceNotFound
            }

            return device.status
        case .physical:
            do {
                try await processService.perform(
                    .axe, with: ["--output", "json", "doctor", "--udid", device.id], timeout: Self.processTimeout,
                )
                return .booted
            } catch {
                logger.info("Physical device \(device.id) is not ready: \(error.localizedDescription)")
                throw DevicesServiceError.physicalDeviceNotReady(physicalDeviceNotReadyReason(from: error))
            }
        }
    }

    func create(name: String, runtime: DeviceRuntime, device: DeviceRuntime.SupportedDevice) async throws -> Device {
        let arguments = ["simctl", "create", name, device.id, runtime.id]
        let output = try await processService.perform(.xcrun, with: arguments)
        let deviceID = output.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !deviceID.isEmpty else {
            throw DevicesServiceError.createFailed
        }

        let devices = try await loadDevices()
        guard let device = devices.first(where: { $0.id == deviceID }) else {
            throw DevicesServiceError.createFailed
        }

        return device
    }

    func remove(_ device: Device) async throws {
        switch device.kind {
        case .virtual:
            let arguments = ["simctl", "delete", device.id]
            let output = try await processService.perform(.xcrun, with: arguments)
            let lowercasedOutput = output.lowercased()

            if lowercasedOutput.contains("error") || lowercasedOutput.contains("failed")
                || lowercasedOutput.contains("unable") {
                throw DevicesServiceError.deleteFailed
            }
        case .physical:
            throw DevicesServiceError.unsupportedOnPhysicalDevice
        }
    }

    func boot(_ device: Device) async throws {
        switch device.kind {
        case .virtual:
            let bootArguments = ["simctl", "boot", device.id]
            let bootStatusArguments = ["simctl", "bootstatus", device.id, "-b"]
            let bootOutput = try await processService.perform(.xcrun, with: bootArguments)
            let bootStatusOutput = try await processService.perform(.xcrun, with: bootStatusArguments)

            let deviceHubOpened = (try? await processService.perform(.open, with: ["-a", "DeviceHub"])) != nil
            if !deviceHubOpened {
                try? await processService.perform(.open, with: ["-a", "Simulator"])
            }

            // Warm up the simulator's remote automation session for Xcode 27+ (Device Hub).
            // The first AXe call after boot bootstraps accessibility and testmanagerd inside
            // the simulator, which has a hard 5-second timeout and can be exceeded on a cold
            // simulator. Running one describe-ui right after boot absorbs this delay, so
            // subsequent actions no longer fail with a session creation timeout.
            do {
                try await processService.perform(
                    .axe, with: ["describe-ui", "--udid", device.id], timeout: Self.processTimeout,
                )
            } catch {
                logger.error("Accessibility warm-up failed for device \(device.id): \(error.localizedDescription)")
            }

            let lowercasedOutput = (bootOutput + bootStatusOutput).lowercased()

            if lowercasedOutput.contains("error") || lowercasedOutput.contains("failed")
                || lowercasedOutput.contains("unable") {
                throw DevicesServiceError.bootFailed
            }
        case .physical:
            throw DevicesServiceError.unsupportedOnPhysicalDevice
        }
    }

    func shutdown(_ device: Device) async throws {
        switch device.kind {
        case .virtual:
            let arguments = ["simctl", "shutdown", device.id]
            let output = try await processService.perform(.xcrun, with: arguments)
            let lowercasedOutput = output.lowercased()

            if lowercasedOutput.contains("error") || lowercasedOutput.contains("failed")
                || lowercasedOutput.contains("unable") {
                throw DevicesServiceError.shutdownFailed
            }
        case .physical:
            throw DevicesServiceError.unsupportedOnPhysicalDevice
        }
    }

    func takeSnapshot(from device: Device) async throws -> SnapshotData {
        let snapshotID = UUID()
        let snapshotURL: URL = directoryProvider.cacheDirectoryURL.appendingPathComponent("\(snapshotID).png")
        defer { try? FileManager.default.removeItem(at: snapshotURL) }
        let arguments = ["screenshot", "--udid", device.id, "--output", snapshotURL.path()]
        try await processService.perform(.axe, with: arguments, timeout: Self.processTimeout)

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
            operatingSystem: device.operatingSystem,
            createdDate: .now,
        )
    }

    func streamSnapshots(from device: Device, framesPerSecond: Int) -> AsyncThrowingStream<SnapshotData, Error> {
        AsyncThrowingStream(snapshotsProducer: { continuation in
            var didReceiveFrame: Bool = false

            if device.kind == .virtual {
                do {
                    try await streamVideoFrames(from: device, framesPerSecond: framesPerSecond) { frame in
                        didReceiveFrame = true
                        continuation.yield(frame)
                    }
                } catch {
                    guard !didReceiveFrame, !Task.isCancelled else {
                        throw error
                    }

                    logger.error(
                        "AXe video stream failed to start for device \(device.id): \(error.localizedDescription). Falling back to screenshots"
                    )
                }
            }

            guard !didReceiveFrame, !Task.isCancelled else {
                return
            }

            try await continuation.yieldSnapshots(framesPerSecond: pollingFramesPerSecond) {
                try await takeSnapshot(from: device)
            }
        })
    }

    func perform(_ action: Action, device: Device, environments: [ProjectEnvironment]) async throws {
        let scaleFactor = device.parameters.scaleFactor
        let arguments: [String]

        switch action.type {
        case let .tap(point):
            arguments = tapArguments(at: point, on: device)
        case let .tapElement(selector):
            arguments = try await tapArguments(at: tapPoint(for: selector, on: device), on: device)
        case let .longPress(point, duration):
            arguments = tapArguments(at: point, holdingFor: duration, on: device)
        case let .longPressElement(selector, duration):
            arguments = try await tapArguments(
                at: tapPoint(for: selector, on: device),
                holdingFor: duration,
                on: device,
            )
        case let .swipe(startPoint, endPoint):
            let startX = startPoint.x / scaleFactor
            let startY = startPoint.y / scaleFactor
            let endX = endPoint.x / scaleFactor
            let endY = endPoint.y / scaleFactor
            arguments = [
                "swipe", "--start-x", startX.description, "--start-y", startY.description, "--end-x", endX.description,
                "--end-y", endY.description, "--udid", device.id,
            ]
        case let .type(string):
            let resolvedString = string.substituting(environments: environments)
            arguments = ["type", resolvedString, "--udid", device.id]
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
            try await processService.perform(.axe, with: arguments)
        } catch where Task.isCancelled {
            throw CancellationError()
        } catch {
            // Retry once after a delay: on a cold simulator the first AXe input command can fail
            // (for example with "The simulator reported an inconsistent screen layout. Try again."
            // or a remote automation session timeout), while the failed attempt still leaves the
            // simulator-side daemon running, so a second attempt usually succeeds.
            logger.error("AXe action \(arguments) failed: \(error.localizedDescription). Retrying in 1 second")
            try await Task.sleep(for: .seconds(1))
            try await processService.perform(.axe, with: arguments)
        }
    }

    func loadUIHierarchy(from device: Device) async throws -> [UIElement] {
        let arguments = ["describe-ui", "--udid", device.id]
        let output = try await processService.perform(.axe, with: arguments, timeout: Self.processTimeout)

        guard let data = output.data(using: .utf8) else {
            return []
        }

        let nodes = try decoder.decode([AxeUINode].self, from: data)
        let scale = Double(device.parameters.scaleFactor)
        return nodes.flatMap { $0.flatten() }.map { $0.scaled(by: scale) }
    }
}

// MARK: - Nested Types

private extension AppleDevicesService {
    struct AxeUINode: Decodable {
        // MARK: Nested Types

        struct Frame: Decodable {
            let x: Double
            let y: Double
            let width: Double
            let height: Double
        }

        enum CodingKeys: String, CodingKey {
            case frame
            case type
            case axLabel = "AXLabel"
            case axUniqueID = "AXUniqueId"
            case roleDescription = "role_description"
            case children
        }

        // MARK: Properties

        let frame: Frame
        let type: String?
        let axLabel: String?
        let axUniqueID: String?
        let roleDescription: String?
        let children: [AxeUINode]?

        // MARK: Functions

        func flatten() -> [UIElement] {
            let element = UIElement(
                x: frame.x,
                y: frame.y,
                width: frame.width,
                height: frame.height,
                type: type ?? "",
                name: axLabel ?? "",
                elementDescription: roleDescription ?? "",
                identifier: axUniqueID ?? "",
            )
            let childElements = (children ?? []).flatMap { $0.flatten() }
            return [element] + childElements
        }
    }

    struct AxePhysicalDevicesOutput: Decodable {
        // MARK: Nested Types

        struct Payload: Decodable {
            let result: Result
        }

        struct Result: Decodable {
            let devices: [PhysicalDevice]
        }

        struct PhysicalDevice: Decodable {
            let udid: String
            let name: String
            let model: String
            let checks: [AxeCheck]
        }

        // MARK: Properties

        let data: Payload
    }

    struct AxeCheck: Decodable {
        let status: String
        let message: String?
    }

    struct AxeDoctorOutput: Decodable {
        // MARK: Nested Types

        struct Payload: Decodable {
            let result: Result?
        }

        struct Result: Decodable {
            let checks: [AxeCheck]
        }

        struct Failure: Decodable {
            let message: String
        }

        // MARK: Properties

        let data: Payload?
        let error: Failure?
    }
}

// MARK: - Private Methods

private extension AppleDevicesService {
    func tapArguments(at point: Point, on device: Device) -> [String] {
        let scaleFactor = device.parameters.scaleFactor
        let x = point.x / scaleFactor
        let y = point.y / scaleFactor
        return ["touch", "-x", x.description, "-y", y.description, "--down", "--up", "--udid", device.id]
    }

    func tapArguments(at point: Point, holdingFor duration: ActionDuration, on device: Device) -> [String] {
        tapArguments(at: point, on: device) + ["--delay", duration.seconds.description]
    }

    func physicalDeviceNotReadyReason(from error: ProcessServiceError) -> String {
        guard
            case let .processExecutionFailed(_, output) = error,
            let report = try? decoder.decode(AxeDoctorOutput.self, from: Data(output.utf8))
        else {
            return error.errorMessage
        }

        let blockedCheck = report.data?.result?.checks.first { $0.status == "blocked" }

        return blockedCheck?.message ?? report.error?.message ?? error.errorMessage
    }

    func parsePhysicalDevices(from output: String) throws -> [Device] {
        let response = try decoder.decode(AxePhysicalDevicesOutput.self, from: Data(output.utf8))

        return response.data.result.devices.map { physicalDevice in
            let traits = deviceTraits(for: physicalDevice.model.lowercased())
            let isReady = physicalDevice.checks.allSatisfy { $0.status == "ready" }

            return Device(
                id: physicalDevice.udid,
                name: physicalDevice.name,
                operatingSystem: traits.operatingSystem,
                status: isReady ? .booted : .shutdown,
                kind: .physical,
                parameters: Device.Parameters(
                    scaleFactor: traits.scaleFactor
                ),
            )
        }
    }

    func deviceTraits(for deviceType: String) -> (operatingSystem: OperatingSystem, scaleFactor: Int) {
        switch deviceType {
        case let type where type.contains("iphone"):
            (.ios, 3)
        case let type where type.contains("ipad"):
            (.ios, 2)
        case let type where type.contains("watch"):
            (.watchos, 2)
        default:
            (.ios, 2)
        }
    }

    func parseDevices(from output: String) -> [Device] {
        let lines =
            output
                .components(separatedBy: .newlines)
                .filter { !$0.isEmpty }

        return lines.compactMap { line in
            let components =
                line
                    .components(separatedBy: "|")
                    .map {
                        $0.trimmingCharacters(in: .whitespaces)
                    }

            guard components.count >= 5 else {
                return nil
            }

            guard
                let id = components[safe: 0],
                let name = components[safe: 1],
                let status = components[safe: 2]?.lowercased(),
                let deviceType = components[safe: 3]?.lowercased()
            else {
                return nil
            }

            let deviceStatus = DeviceStatus(rawValue: status) ?? .shutdown

            let traits = deviceTraits(for: deviceType)

            return Device(
                id: id,
                name: name,
                operatingSystem: traits.operatingSystem,
                status: deviceStatus,
                kind: .virtual,
                parameters: Device.Parameters(
                    scaleFactor: traits.scaleFactor
                ),
            )
        }
    }

    func streamVideoFrames(
        from device: Device,
        framesPerSecond: Int,
        onFrame: @escaping (SnapshotData) -> Void,
    ) async throws {
        let scaleFactor: Int = max(device.parameters.scaleFactor, 1)
        let arguments: [String] = [
            "stream-video",
            "--udid", device.id,
            "--format", "raw",
            "--fps", framesPerSecond.description,
            "--quality", streamQuality.description,
            "--scale", (1.0 / Double(scaleFactor)).description,
        ]
        var parser: RawFrameParser = RawFrameParser()

        try await processService.stream(.axe, with: arguments) { chunk in
            for frameData in try parser.append(chunk) {
                guard let frameSize = frameData.imagePixelSize else {
                    continue
                }

                onFrame(
                    SnapshotData(
                        data: frameData,
                        size: CGSize(
                            width: frameSize.width * CGFloat(scaleFactor),
                            height: frameSize.height * CGFloat(scaleFactor),
                        ),
                        operatingSystem: device.operatingSystem,
                        createdDate: .now,
                    )
                )
            }
        }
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
