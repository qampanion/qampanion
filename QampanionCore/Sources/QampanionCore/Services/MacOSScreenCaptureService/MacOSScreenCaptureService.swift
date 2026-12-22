//
//  MacOSScreenCaptureService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import Foundation
import Logging
import Mockable
import ScreenCaptureKit

@Mockable
protocol MacOSScreenCaptureServicing: Sendable {
    /// Captures the area of the window at 1 pixel per point, without the shadow and the cursor. Returns PNG data.
    /// The image also shows the menus and popovers of the same app, but no windows of other apps.
    func captureImage(of window: MacOSWindow) async throws -> Data
}

struct MacOSScreenCaptureService: MacOSScreenCaptureServicing {
    // MARK: Properties

    private let logger: Logger = Logger(MacOSScreenCaptureService.self)

    // MARK: Functions

    func captureImage(of window: MacOSWindow) async throws -> Data {
        do {
            let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            guard
                let application = content.applications.first(where: { $0.processID == window.processIdentifier }),
                let display = content.displays.max(by: { intersectionArea($0, window) < intersectionArea($1, window) }),
                intersectionArea(display, window) > 0
            else {
                throw DevicesServiceError.macOSSystemCallFailed(localized("Devices.Error.MacOSScreenCaptureFailed"))
            }

            let configuration = SCStreamConfiguration()
            configuration.sourceRect = window.frame.offsetBy(dx: -display.frame.minX, dy: -display.frame.minY)
            configuration.width = Int(window.frame.width.rounded())
            configuration.height = Int(window.frame.height.rounded())
            configuration.captureResolution = .nominal
            configuration.showsCursor = false

            let image = try await SCScreenshotManager.captureImage(
                contentFilter: SCContentFilter(display: display, including: [application], exceptingWindows: []),
                configuration: configuration,
            )
            guard let data = image.data else {
                throw DevicesServiceError.macOSSystemCallFailed(localized("Devices.Error.MacOSScreenCaptureFailed"))
            }
            return data
        } catch let error as DevicesServiceError {
            throw error
        } catch {
            logger.error("Screen capture failed: \(error)")
            throw DevicesServiceError.macOSSystemCallFailed(localized("Devices.Error.MacOSScreenCaptureFailed"))
        }
    }
}

// MARK: - Private Methods

private extension MacOSScreenCaptureService {
    func intersectionArea(_ display: SCDisplay, _ window: MacOSWindow) -> CGFloat {
        let intersection = display.frame.intersection(window.frame)
        return intersection.isNull ? 0 : intersection.width * intersection.height
    }
}
