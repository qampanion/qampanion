//
//  AXUIElement+Attributes.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import ApplicationServices

extension AXUIElement {
    // MARK: Computed Properties

    /// Returns the frame from AXPosition and AXSize, in global points, or `nil` when one of them is missing.
    var frame: CGRect? {
        guard
            let positionValue = value(of: kAXPositionAttribute, as: AXValue.self),
            let sizeValue = value(of: kAXSizeAttribute, as: AXValue.self)
        else {
            return nil
        }

        var origin = CGPoint.zero
        var size = CGSize.zero
        guard
            AXValueGetValue(positionValue, .cgPoint, &origin),
            AXValueGetValue(sizeValue, .cgSize, &size)
        else {
            return nil
        }

        return CGRect(origin: origin, size: size)
    }

    /// Returns the process ID of the element, or `nil`.
    var processIdentifier: pid_t? {
        var identifier: pid_t = 0
        guard AXUIElementGetPid(self, &identifier) == .success else {
            return nil
        }

        return identifier
    }

    // MARK: Functions

    /// Returns the value of the attribute, or `nil` when it is missing, fails, or has another type.
    /// Checks the Core Foundation type for `AXUIElement` and `AXValue`.
    func value<Value>(of attribute: String, as type: Value.Type = Value.self) -> Value? {
        var result: CFTypeRef?
        guard
            AXUIElementCopyAttributeValue(self, attribute as CFString, &result) == .success,
            let result
        else {
            return nil
        }

        let typeIdentifier = CFGetTypeID(result)
        if Value.self == AXUIElement.self, typeIdentifier != AXUIElementGetTypeID() {
            return nil
        }
        if Value.self == AXValue.self, typeIdentifier != AXValueGetTypeID() {
            return nil
        }

        return result as? Value
    }

    /// Sets the AX messaging timeout of the element, in seconds.
    func setMessagingTimeout(_ seconds: Float) {
        AXUIElementSetMessagingTimeout(self, seconds)
    }

    /// Returns the deepest element at the point, in global points, and the AX result code.
    func element(at point: CGPoint) -> (element: AXUIElement?, result: AXError) {
        var element: AXUIElement?
        let result = AXUIElementCopyElementAtPosition(self, Float(point.x), Float(point.y), &element)
        return (element, result)
    }

    /// Returns the window of the application element whose frame matches the frame, else the main window.
    func window(matching frame: CGRect) -> AXUIElement? {
        let windows = value(of: kAXWindowsAttribute, as: [AXUIElement].self) ?? []
        return windows.first { $0.frame?.isEqual(to: frame) ?? false }
            ?? value(of: kAXMainWindowAttribute, as: AXUIElement.self)
    }

    /// Sets the attribute and returns the AX result code.
    @discardableResult
    func setValue(_ value: CFTypeRef, of attribute: String) -> AXError {
        AXUIElementSetAttributeValue(self, attribute as CFString, value)
    }
}
