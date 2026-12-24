//
//  MacOSDevicesService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import CoreGraphics
import Foundation
import Logging

struct MacOSDevicesService: DevicesServicing {
    // MARK: Properties

    private let permissionsService: MacOSPermissionsServicing
    private let targetAppStorageService: MacOSTargetAppStorageServicing
    private let appProcessService: MacOSAppProcessServicing
    private let windowService: MacOSWindowServicing
    private let screenCaptureService: MacOSScreenCaptureServicing
    private let accessibilityService: MacOSAccessibilityServicing
    private let inputService: MacOSInputServicing

    private let logger: Logger = Logger(MacOSDevicesService.self)
    private let deviceID = "this-mac"
    private let pollingFramesPerSecond: Int = 2
    private let windowSettleInterval: Duration = .milliseconds(50)
    private let windowSettleTimeout: Duration = .milliseconds(1500)
    private let pointRetryDelay: Duration = .milliseconds(200)
    private let absenceCheckAttempts: Int = 3
    private let absenceCheckInterval: Duration

    // MARK: Lifecycle

    init(
        permissionsService: MacOSPermissionsServicing,
        targetAppStorageService: MacOSTargetAppStorageServicing,
        appProcessService: MacOSAppProcessServicing,
        windowService: MacOSWindowServicing,
        screenCaptureService: MacOSScreenCaptureServicing,
        accessibilityService: MacOSAccessibilityServicing,
        inputService: MacOSInputServicing,
        absenceCheckInterval: Duration = .seconds(5),
    ) {
        self.permissionsService = permissionsService
        self.targetAppStorageService = targetAppStorageService
        self.appProcessService = appProcessService
        self.windowService = windowService
        self.screenCaptureService = screenCaptureService
        self.accessibilityService = accessibilityService
        self.inputService = inputService
        self.absenceCheckInterval = absenceCheckInterval
    }

    // MARK: Functions

    func loadDevices() async throws -> [Device] {
        [makeThisMac(status: currentStatus())]
    }

    /// Returns `shutdown` while a permission is missing. `boot` shows the system prompts.
    func loadStatus(for device: Device) async throws -> DeviceStatus {
        currentStatus()
    }

    func create(name: String, runtime: DeviceRuntime, device: DeviceRuntime.SupportedDevice) async throws -> Device {
        throw DevicesServiceError.unsupportedOnPhysicalDevice
    }

    func remove(_ device: Device) async throws {
        throw DevicesServiceError.unsupportedOnPhysicalDevice
    }

    /// Shows the system prompts for the missing permissions and throws when one is still missing.
    func boot(_ device: Device) async throws {
        let missingPermissions = await permissionsService.requestMissingPermissions()
        guard missingPermissions.isEmpty else {
            throw DevicesServiceError.macOSPermissionsMissing(missingPermissions)
        }
    }

    func shutdown(_ device: Device) async throws {
        throw DevicesServiceError.unsupportedOnPhysicalDevice
    }

    /// Brings the target app to the front, resizes its window to 1200×700 points when possible and captures it.
    /// Snapshots for a comparison get the same size as the recorded ones,
    /// because every recorded snapshot also comes from this method.
    func takeSnapshot(from device: Device) async throws -> SnapshotData {
        try ensurePermissions()

        return try await performActivated { target in
            let window = try await windowService.resizeToDefaultSize(target.window)
            return try await captureSnapshot(of: window, on: device)
        }
    }

    /// Captures the target window without activation and without resize, so the preview does not steal the focus.
    func streamSnapshots(from device: Device, framesPerSecond: Int) -> AsyncThrowingStream<SnapshotData, Error> {
        AsyncThrowingStream(snapshotsProducer: { continuation in
            try await continuation.yieldSnapshots(framesPerSecond: pollingFramesPerSecond) {
                try ensurePermissions()
                let target = try await resolveTarget()
                return try await captureSnapshot(of: target.window, on: device)
            }
        })
    }

    /// Brings the target app to the front and resizes its window to the size of a snapshot before each action except
    /// `wait`, so that points and elements match the recorded snapshot. The window is read after the activation,
    /// because an app can hide its window while it is in the background.
    func perform(_ action: Action, device: Device, environments: [ProjectEnvironment]) async throws {
        try ensurePermissions()

        if case let .wait(duration) = action.type {
            try await Task.sleep(for: .seconds(duration.seconds))
            return
        }

        try await performActivated { activeTarget in
            var target = activeTarget
            target.window = try await windowService.resizeToDefaultSize(activeTarget.window)

            switch action.type {
            case let .tap(point):
                try await click(at: point, holdingFor: .zero, in: target, on: device)
            case let .tapElement(selector):
                try await click(at: tapPoint(for: selector, on: device), holdingFor: .zero, in: target, on: device)
            case let .longPress(point, duration):
                try await click(at: point, holdingFor: .seconds(duration.seconds), in: target, on: device)
            case let .longPressElement(selector, duration):
                try await click(
                    at: tapPoint(for: selector, on: device),
                    holdingFor: .seconds(duration.seconds),
                    in: target,
                    on: device,
                )
            case let .swipe(startPoint, endPoint):
                try await scroll(from: startPoint, to: endPoint, in: target, on: device)
            case let .type(string):
                try await type(string.substituting(environments: environments), to: target)
            case let .assertVisible(selector):
                try await assertVisible(selector, on: device)
            case let .assertNotVisible(selector):
                try await assertAbsent(selector, on: device)
            case .wait:
                break
            }
        }
    }

    /// Brings the target app to the front and reads its UI.
    func loadUIHierarchy(from device: Device) async throws -> [UIElement] {
        try await loadElements(from: device).elements
    }
}

// MARK: - Private Methods

private extension MacOSDevicesService {
    struct Target {
        let name: String
        let processIdentifier: pid_t
        var window: MacOSWindow
    }

    func makeThisMac(status: DeviceStatus) -> Device {
        Device(
            id: deviceID,
            name: localized("Devices.ThisMac.Name"),
            operatingSystem: .macos,
            status: status,
            kind: .physical,
            parameters: Device.Parameters(scaleFactor: 1),
        )
    }

    func currentStatus() -> DeviceStatus {
        permissionsService.loadMissingPermissions().isEmpty ? .booted : .shutdown
    }

    func ensurePermissions() throws {
        let missingPermissions = permissionsService.loadMissingPermissions()
        guard missingPermissions.isEmpty else {
            throw DevicesServiceError.macOSPermissionsMissing(missingPermissions)
        }
    }

    func resolveTarget() async throws -> Target {
        let app = try await resolveApp()

        guard let window = try await windowService.loadTargetWindow(of: app.processIdentifier) else {
            throw makeWindowNotFoundError(appName: app.name)
        }

        return Target(name: app.name, processIdentifier: app.processIdentifier, window: window)
    }

    func makeWindowNotFoundError(appName: String) -> DevicesServiceError {
        .macOSTargetNotReady(localized("Devices.Error.MacOSWindowNotFound_\(appName)"))
    }

    func resolveApp() async throws -> (name: String, processIdentifier: pid_t) {
        guard let targetApp = await targetAppStorageService.load() else {
            throw DevicesServiceError.macOSTargetNotReady(localized("Devices.Error.MacOSTargetAppNotLaunched"))
        }

        guard let processIdentifier = appProcessService.loadProcessIdentifier(of: targetApp) else {
            throw DevicesServiceError
                .macOSTargetNotReady(localized("Devices.Error.MacOSTargetAppNotRunning_\(targetApp.name)"))
        }

        return (targetApp.name, processIdentifier)
    }

    func loadElements(from device: Device) async throws -> (elements: [UIElement], isComplete: Bool) {
        try ensurePermissions()

        return try await performActivated { target in
            let tree = try await accessibilityService.loadTree(
                of: target.window,
                menuWindows: windowService.loadMenuWindows(of: target.processIdentifier),
            )

            if !tree.isComplete {
                logger.warning("The accessibility tree of \(target.name) is not complete")
            }

            let elements = tree.root.makeUIElements(
                in: target.window.frame,
                scaleFactor: device.parameters.scaleFactor,
            )
            return (elements, tree.isComplete)
        }
    }

    /// Checks that no element matches the selector. An incomplete tree cannot prove that, so it is read again.
    func assertAbsent(_ selector: ElementSelector, on device: Device) async throws {
        var failure = DevicesServiceError.macOSSystemCallFailed(localized("Devices.Error.MacOSScreenNotFullyRead"))

        for attempt in 1...absenceCheckAttempts {
            let (elements, isComplete) = try await loadElements(from: device)

            if selector.tapPoint(in: elements) != nil {
                failure = .elementStillVisible(selector.summary)
            } else if isComplete {
                return
            }

            if attempt < absenceCheckAttempts {
                try await Task.sleep(for: absenceCheckInterval)
            }
        }

        throw failure
    }

    func click(at point: Point, holdingFor duration: Duration, in target: Target, on device: Device) async throws {
        try await performPointerInput(at: point, in: target, on: device) { globalPoint in
            try await inputService.click(at: globalPoint, holdingFor: duration)
        }
    }

    func scroll(from startPoint: Point, to endPoint: Point, in target: Target, on device: Device) async throws {
        let scaleFactor = CGFloat(device.parameters.scaleFactor)
        let offset = CGVector(
            dx: CGFloat(endPoint.x - startPoint.x) / scaleFactor,
            dy: CGFloat(endPoint.y - startPoint.y) / scaleFactor,
        )

        try await performPointerInput(at: startPoint, in: target, on: device) { globalPoint in
            try await inputService.scroll(at: globalPoint, by: offset)
        }
    }

    func type(_ text: String, to target: Target) async throws {
        guard accessibilityService.hasFocusedTextInput(in: target.processIdentifier) else {
            throw DevicesServiceError.macOSTargetNotReady(localized("Devices.Error.MacOSTextInputNotFocused"))
        }

        try await inputService.type(text, to: target.processIdentifier)
    }

    /// Checks that the target window owns the point, runs the input and restores the cursor.
    func performPointerInput(
        at point: Point,
        in target: Target,
        on device: Device,
        _ input: (CGPoint) async throws -> Void,
    ) async throws {
        let scaleFactor = CGFloat(device.parameters.scaleFactor)
        var globalPoint = makeGlobalPoint(point, in: target, scaleFactor: scaleFactor)

        if try !isOwned(globalPoint, by: target) {
            try await Task.sleep(for: pointRetryDelay)
            let refreshedTarget = try await resolveTarget()
            globalPoint = makeGlobalPoint(point, in: refreshedTarget, scaleFactor: scaleFactor)

            guard try isOwned(globalPoint, by: refreshedTarget) else {
                throw DevicesServiceError
                    .macOSTargetNotReady(localized("Devices.Error.MacOSPointOutsideTargetWindow"))
            }
        }

        let cursorPosition = inputService.loadCursorPosition()
        defer { inputService.moveCursor(to: cursorPosition) }

        try await input(globalPoint)
    }

    func makeGlobalPoint(_ point: Point, in target: Target, scaleFactor: CGFloat) -> CGPoint {
        CGPoint(
            x: target.window.frame.minX + CGFloat(point.x) / scaleFactor,
            y: target.window.frame.minY + CGFloat(point.y) / scaleFactor,
        )
    }

    func isOwned(_ globalPoint: CGPoint, by target: Target) throws -> Bool {
        guard target.window.frame.contains(globalPoint) else {
            return false
        }

        return try accessibilityService.loadProcessIdentifier(at: globalPoint) == target.processIdentifier
    }

    /// Reads the target window until its frame stays the same between two reads, because the window of an app
    /// that was just brought to the front can appear late or still change its size.
    /// Returns the last read after 1.5 seconds. Throws when the app has no window then.
    func resolveSettledTarget(of app: (name: String, processIdentifier: pid_t)) async throws -> Target {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: windowSettleTimeout)
        var previousWindow: MacOSWindow?

        while true {
            let window = try await windowService.loadTargetWindow(of: app.processIdentifier)
            let isTimedOut = clock.now >= deadline

            if let window {
                let isSettled = window.id == previousWindow?.id && window.frame == previousWindow?.frame
                if isSettled || isTimedOut {
                    return Target(name: app.name, processIdentifier: app.processIdentifier, window: window)
                }
            } else if isTimedOut {
                throw makeWindowNotFoundError(appName: app.name)
            }

            previousWindow = window
            try await Task.sleep(for: windowSettleInterval)
        }
    }

    /// Brings the target app to the front, reads its window and runs the work. The window is read after the
    /// activation, because an app can hide its window or show another one while it is in the background.
    /// Does not bring the previous app back. The app that starts a run does it when the run ends.
    func performActivated<Result>(_ work: (Target) async throws -> Result) async throws -> Result {
        let app = try await resolveApp()
        try await windowService.activate(processIdentifier: app.processIdentifier, raising: nil)

        return try await work(resolveSettledTarget(of: app))
    }

    func captureSnapshot(of window: MacOSWindow, on device: Device) async throws -> SnapshotData {
        let data = try await screenCaptureService.captureImage(of: window)
        let scaleFactor = CGFloat(device.parameters.scaleFactor)

        return SnapshotData(
            data: data,
            size: CGSize(width: window.frame.width * scaleFactor, height: window.frame.height * scaleFactor),
            operatingSystem: .macos,
            createdDate: .now,
        )
    }
}
