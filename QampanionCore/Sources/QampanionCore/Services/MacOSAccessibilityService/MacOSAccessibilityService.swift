//
//  MacOSAccessibilityService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import ApplicationServices
import CoreGraphics
import Foundation
import Mockable

@Mockable
protocol MacOSAccessibilityServicing: Sendable {
    /// Reads the accessibility tree of the window. Stops at the depth, node and time limits.
    func loadTree(of window: MacOSWindow) async throws -> MacOSAccessibilityTree
    /// Returns the process ID of the app that owns the UI element at the point, in global points.
    /// Returns `nil` when no UI element is at the point.
    /// - Throws: `DevicesServiceError.macOSSystemCallFailed` when the Accessibility call fails.
    func loadProcessIdentifier(at point: CGPoint) throws -> pid_t?
    /// Returns `true` when the focused UI element of the app accepts text.
    func hasFocusedTextInput(in processIdentifier: pid_t) -> Bool
}

struct MacOSAccessibilityService: MacOSAccessibilityServicing {
    // MARK: Properties

    private let queue = DispatchQueue(label: "com.qampanion.macos-accessibility")
    private let messagingTimeout: Float = 1
    private let maxDepth = 24
    private let maxNodeCount = 8000
    private let readTimeout = Duration.seconds(10)
    private let textRoles: Set = ["AXTextField", "AXTextArea", "AXComboBox"]

    // MARK: Functions

    /// Reads the tree on a serial queue, because the AX calls block the thread for up to the read timeout.
    func loadTree(of window: MacOSWindow) async throws -> MacOSAccessibilityTree {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                continuation.resume(with: Result { try readTree(of: window) })
            }
        }
    }

    func loadProcessIdentifier(at point: CGPoint) throws -> pid_t? {
        var element: AXUIElement?
        let systemWide = AXUIElementCreateSystemWide()
        systemWide.setMessagingTimeout(messagingTimeout)
        let result = AXUIElementCopyElementAtPosition(
            systemWide,
            Float(point.x),
            Float(point.y),
            &element,
        )
        switch result {
        case .success:
            return element?.processIdentifier
        case .noValue:
            return nil
        case .apiDisabled:
            throw DevicesServiceError.macOSPermissionsMissing([.accessibility])
        default:
            throw DevicesServiceError.macOSSystemCallFailed(localized("Devices.Error.MacOSAccessibilityFailed"))
        }
    }

    func hasFocusedTextInput(in processIdentifier: pid_t) -> Bool {
        let application = AXUIElementCreateApplication(processIdentifier)
        application.setMessagingTimeout(messagingTimeout)

        guard let element = application.value(of: kAXFocusedUIElementAttribute, as: AXUIElement.self) else {
            return false
        }

        if let role = element.value(of: kAXRoleAttribute, as: String.self), textRoles.contains(role) {
            return true
        }

        var isSettable = DarwinBoolean(false)
        let result = AXUIElementIsAttributeSettable(element, kAXValueAttribute as CFString, &isSettable)
        return result == .success && isSettable.boolValue
    }
}

// MARK: - Private Methods

private extension MacOSAccessibilityService {
    func readTree(of window: MacOSWindow) throws -> MacOSAccessibilityTree {
        guard AXIsProcessTrusted() else {
            throw DevicesServiceError.macOSPermissionsMissing([.accessibility])
        }

        var reader = MacOSAccessibilityTreeReader(
            limits: MacOSAccessibilityReadLimits(
                maxDepth: maxDepth,
                maxNodeCount: maxNodeCount,
                deadline: .now + readTimeout,
            )
        )

        let application = AXUIElementCreateApplication(window.processIdentifier)
        application.setMessagingTimeout(messagingTimeout)

        guard
            let windowElement = application.window(matching: window.frame),
            let root = try reader.readNode(windowElement, depth: 0, clip: window.frame)
        else {
            throw DevicesServiceError.macOSSystemCallFailed(localized("Devices.Error.MacOSAccessibilityFailed"))
        }

        return MacOSAccessibilityTree(root: root, isComplete: reader.isComplete)
    }
}
