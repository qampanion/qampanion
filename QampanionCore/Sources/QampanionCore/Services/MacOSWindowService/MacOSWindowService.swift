//
//  MacOSWindowService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import AppKit
import ApplicationServices
import CoreGraphics
import Logging
import Mockable

@Mockable
protocol MacOSWindowServicing: Sendable {
    /// Returns the target window of the process: the focused window, else the main window, else the first
    /// standard window. Returns `nil` when the process has no such window on screen.
    func loadTargetWindow(of processIdentifier: pid_t) async throws -> MacOSWindow?
    /// Returns the on-screen windows of the open menus of the process.
    func loadMenuWindows(of processIdentifier: pid_t) -> [MacOSWindow]
    /// Sets the window size, in points. Moves the window into the visible frame of the main display when a part
    /// of it is off screen. Returns the window with its new frame.
    func resize(_ window: MacOSWindow, to size: CGSize) async throws -> MacOSWindow
    /// Makes the app frontmost and raises the window when it is given. Waits up to 1.5 seconds.
    /// - Throws: `DevicesServiceError.macOSTargetNotReady` when the app is still not frontmost.
    func activate(processIdentifier: pid_t, raising window: MacOSWindow?) async throws
}

extension MacOSWindowServicing {
    /// Resizes the window to 1200×700 points, the size of a new snapshot and of a window after the launch.
    /// Returns the window with its real frame.
    /// Does not throw when the window refuses the size, for example because of the minimum or maximum size of the app.
    func resizeToDefaultSize(_ window: MacOSWindow) async throws -> MacOSWindow {
        let defaultWindowSize = CGSize(width: 1200, height: 700)
        guard !window.frame.size.isEqual(to: defaultWindowSize) else {
            return window
        }

        let logger = Logger(MacOSWindowServicing.self)
        let resizedWindow: MacOSWindow
        do {
            resizedWindow = try await resize(window, to: defaultWindowSize)
        } catch let DevicesServiceError.macOSTargetNotReady(details) {
            logger.info("The window refused the size \(defaultWindowSize.roundedDescription): \(details)")
            return try await loadTargetWindow(of: window.processIdentifier) ?? window
        }

        if !resizedWindow.frame.size.isEqual(to: defaultWindowSize) {
            let actualSize = resizedWindow.frame.size.roundedDescription
            let expectedSize = defaultWindowSize.roundedDescription
            logger.info("The window keeps the size \(actualSize) instead of \(expectedSize)")
        }
        return resizedWindow
    }
}

struct MacOSWindowService: MacOSWindowServicing {
    // MARK: Properties

    private let messagingTimeout: Float = 1
    private let resizeTimeout: Duration = .seconds(1)
    private let activationTimeout: Duration = .milliseconds(1500)
    private let pollInterval: Duration = .milliseconds(50)
    private let menuWindowLayer = Int(CGWindowLevelForKey(.popUpMenuWindow))

    // MARK: Functions

    func loadTargetWindow(of processIdentifier: pid_t) async throws -> MacOSWindow? {
        let application = AXUIElementCreateApplication(processIdentifier)
        application.setMessagingTimeout(messagingTimeout)
        let candidate = loadCandidateWindow(of: application)
        let windows = loadScreenWindows(of: processIdentifier)

        let candidateFrame = candidate?.frame
        let matchedWindow = windows.first { window in
            candidateFrame?.isEqual(to: window.frame) ?? false
        }
        let largestWindow = windows.max { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
        return matchedWindow ?? largestWindow
    }

    func loadMenuWindows(of processIdentifier: pid_t) -> [MacOSWindow] {
        loadScreenWindows(of: processIdentifier, layer: menuWindowLayer)
    }

    func resize(_ window: MacOSWindow, to size: CGSize) async throws -> MacOSWindow {
        var newSize = size
        guard
            let axWindow = findAXWindow(for: window),
            let sizeValue = AXValueCreate(.cgSize, &newSize),
            axWindow.setValue(sizeValue, of: kAXSizeAttribute) == .success
        else {
            throw makeResizeFailedError(size: size)
        }
        try await moveIntoVisibleFrameIfNeeded(axWindow, size: size)

        guard let frame = try await loadResizedFrame(of: window, axWindow: axWindow, expectedSize: size) else {
            throw makeResizeFailedError(size: size)
        }
        return MacOSWindow(id: window.id, processIdentifier: window.processIdentifier, frame: frame)
    }

    func activate(processIdentifier: pid_t, raising window: MacOSWindow?) async throws {
        let application = AXUIElementCreateApplication(processIdentifier)
        application.setMessagingTimeout(messagingTimeout)
        application.setValue(kCFBooleanTrue, of: kAXFrontmostAttribute)
        if let window, let axWindow = findAXWindow(for: window) {
            AXUIElementPerformAction(axWindow, kAXRaiseAction as CFString)
            axWindow.setValue(kCFBooleanTrue, of: kAXMainAttribute)
        }

        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: activationTimeout)
        while application.value(of: kAXFrontmostAttribute, as: Bool.self) != true {
            guard clock.now < deadline else {
                let name = NSRunningApplication(processIdentifier: processIdentifier)?.localizedName
                throw DevicesServiceError
                    .macOSTargetNotReady(
                        localized("Devices.Error.MacOSAppNotFrontmost_\(name ?? String(processIdentifier))")
                    )
            }
            try await Task.sleep(for: pollInterval)
        }
    }
}

// MARK: - Private Methods

private extension MacOSWindowService {
    func loadCandidateWindow(of application: AXUIElement) -> AXUIElement? {
        if var focused = application.value(of: kAXFocusedWindowAttribute, as: AXUIElement.self) {
            if focused.value(of: kAXRoleAttribute, as: String.self) == kAXSheetRole,
               let parent = focused.value(of: kAXParentAttribute, as: AXUIElement.self) {
                focused = parent
            }
            return focused
        }
        if let main = application.value(of: kAXMainWindowAttribute, as: AXUIElement.self) {
            return main
        }
        return application.value(of: kAXWindowsAttribute, as: [AXUIElement].self)?.first { window in
            window.value(of: kAXSubroleAttribute, as: String.self) == kAXStandardWindowSubrole
                && window.value(of: kAXMinimizedAttribute, as: Bool.self) != true
        }
    }

    /// Returns the on-screen windows of the process on the layer, front to back. Standard windows are on layer 0.
    func loadScreenWindows(of processIdentifier: pid_t, layer: Int = 0) -> [MacOSWindow] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        return list.compactMap { info -> MacOSWindow? in
            guard
                info[kCGWindowOwnerPID as String] as? pid_t == processIdentifier,
                info[kCGWindowLayer as String] as? Int == layer,
                let number = info[kCGWindowNumber as String] as? CGWindowID,
                let boundsInfo = info[kCGWindowBounds as String] as? NSDictionary,
                let bounds = CGRect(dictionaryRepresentation: boundsInfo)
            else {
                return nil
            }

            return MacOSWindow(id: number, processIdentifier: processIdentifier, frame: bounds)
        }
    }

    func findAXWindow(for window: MacOSWindow) -> AXUIElement? {
        let application = AXUIElementCreateApplication(window.processIdentifier)
        application.setMessagingTimeout(messagingTimeout)
        return application.window(matching: window.frame)
    }

    /// Polls the on-screen frame until it has the expected size and the position that Accessibility reports,
    /// for up to the resize timeout. The window can also move, and the screen shows the move later.
    /// Returns the last frame, or `nil` when the window is not on screen.
    func loadResizedFrame(
        of window: MacOSWindow,
        axWindow: AXUIElement,
        expectedSize: CGSize,
    ) async throws -> CGRect? {
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: resizeTimeout)
        var frame: CGRect?
        while true {
            frame = loadScreenWindows(of: window.processIdentifier).first { $0.id == window.id }?.frame
            let hasExpectedSize = frame?.size.isEqual(to: expectedSize) ?? false
            let hasExpectedPosition = frame.flatMap { axWindow.frame?.isEqual(to: $0) } ?? true
            guard !hasExpectedSize || !hasExpectedPosition, clock.now < deadline else {
                return frame
            }
            try await Task.sleep(for: pollInterval)
        }
    }

    func makeResizeFailedError(size: CGSize) -> DevicesServiceError {
        .macOSTargetNotReady(localized("Devices.Error.MacOSWindowResizeFailed_\(size.roundedDescription)"))
    }

    @MainActor
    func visibleFrames() -> (all: [CGRect], main: CGRect?) {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        func topLeftFrame(of screen: NSScreen) -> CGRect {
            let frame = screen.visibleFrame
            return CGRect(x: frame.minX, y: primaryHeight - frame.maxY, width: frame.width, height: frame.height)
        }
        return (NSScreen.screens.map(topLeftFrame), NSScreen.main.map(topLeftFrame))
    }

    /// Moves the window to the top-left corner of the visible frame of the main display
    /// when its new frame is not inside the visible frame of any screen.
    func moveIntoVisibleFrameIfNeeded(_ axWindow: AXUIElement, size: CGSize) async throws {
        guard let origin = axWindow.frame?.origin else {
            return
        }

        let frames = await visibleFrames()
        let newFrame = CGRect(origin: origin, size: size)
        guard !frames.all.contains(where: { $0.contains(newFrame) }), let mainFrame = frames.main else {
            return
        }

        var position = mainFrame.origin
        if let positionValue = AXValueCreate(.cgPoint, &position) {
            axWindow.setValue(positionValue, of: kAXPositionAttribute)
        }
    }
}
