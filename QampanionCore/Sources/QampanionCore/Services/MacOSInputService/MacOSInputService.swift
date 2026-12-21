//
//  MacOSInputService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import CoreGraphics
import Foundation
import Mockable

@Mockable
protocol MacOSInputServicing: Sendable {
    /// Returns the cursor position, in global points.
    func loadCursorPosition() -> CGPoint
    /// Moves the cursor without a click.
    func moveCursor(to point: CGPoint)
    /// Presses the left mouse button at the point and releases it after the duration. Zero is a click.
    func click(at point: CGPoint, holdingFor duration: Duration) async throws
    /// Scrolls at the point. The content moves by the offset, in points, like under a finger.
    func scroll(at point: CGPoint, by offset: CGVector) async throws
    /// Sends the text as key events to the process only.
    func type(_ text: String, to processIdentifier: pid_t) async throws
}

struct MacOSInputService: MacOSInputServicing {
    // MARK: Properties

    private let scrollEventCount = 10
    private let scrollEventInterval = Duration.milliseconds(30)
    private let keyInterval = Duration.milliseconds(5)
    private let returnKeyCode: CGKeyCode = 36
    private let tabKeyCode: CGKeyCode = 48

    // MARK: Functions

    func loadCursorPosition() -> CGPoint {
        CGEvent(source: nil)?.location ?? .zero
    }

    func moveCursor(to point: CGPoint) {
        CGWarpMouseCursorPosition(point)
    }

    /// Presses the left button and releases it after the duration. Releases it also when the task is cancelled.
    func click(at point: CGPoint, holdingFor duration: Duration) async throws {
        let source = CGEventSource(stateID: .hidSystemState)
        let moved = try makeMouseEvent(.mouseMoved, at: point, source: source)
        let down = try makeMouseEvent(.leftMouseDown, at: point, source: source)
        let up = try makeMouseEvent(.leftMouseUp, at: point, source: source)
        down.setIntegerValueField(.mouseEventClickState, value: 1)
        up.setIntegerValueField(.mouseEventClickState, value: 1)

        moved.post(tap: .cghidEventTap)
        down.post(tap: .cghidEventTap)
        // The button must never stay down, so the up event is posted also when the task is cancelled.
        try? await Task.sleep(for: duration)
        up.post(tap: .cghidEventTap)
        try Task.checkCancellation()
    }

    /// Scrolls with 10 pixel wheel events, 30 ms apart. The sum of the events is the rounded offset.
    func scroll(at point: CGPoint, by offset: CGVector) async throws {
        let source = CGEventSource(stateID: .hidSystemState)
        try makeMouseEvent(.mouseMoved, at: point, source: source).post(tap: .cghidEventTap)

        let totalX = offset.dx.rounded()
        let totalY = offset.dy.rounded()
        for index in 0..<scrollEventCount {
            let deltaX = scrollPart(of: totalX, at: index)
            let deltaY = scrollPart(of: totalY, at: index)
            // The sign with natural scrolling is checked by hand.
            guard let event = CGEvent(
                scrollWheelEvent2Source: source,
                units: .pixel,
                wheelCount: 2,
                wheel1: deltaY,
                wheel2: deltaX,
                wheel3: 0,
            ) else {
                throw DevicesServiceError.macOSSystemCallFailed(localized("Devices.Error.MacOSInputFailed"))
            }
            event.flags = []
            // Without this the event keeps the old cursor position when the move event is not processed yet.
            event.location = point
            event.post(tap: .cghidEventTap)
            if index < scrollEventCount - 1 {
                try await Task.sleep(for: scrollEventInterval)
            }
        }
    }

    /// Posts a key down and a key up event for each character to the process only.
    func type(_ text: String, to processIdentifier: pid_t) async throws {
        let source = CGEventSource(stateID: .hidSystemState)
        for character in text {
            try Task.checkCancellation()
            try postKey(for: character, source: source, to: processIdentifier)
            try await Task.sleep(for: keyInterval)
        }
    }
}

// MARK: - Private Methods

private extension MacOSInputService {
    func makeMouseEvent(_ type: CGEventType, at point: CGPoint, source: CGEventSource?) throws -> CGEvent {
        guard let event = CGEvent(
            mouseEventSource: source,
            mouseType: type,
            mouseCursorPosition: point,
            mouseButton: .left,
        ) else {
            throw DevicesServiceError.macOSSystemCallFailed(localized("Devices.Error.MacOSInputFailed"))
        }
        event.flags = []
        return event
    }

    func scrollPart(of total: CGFloat, at index: Int) -> Int32 {
        let count = CGFloat(scrollEventCount)
        let current = (total * CGFloat(index + 1) / count).rounded()
        let previous = (total * CGFloat(index) / count).rounded()
        return Int32(current - previous)
    }

    func postKey(for character: Character, source: CGEventSource?, to processIdentifier: pid_t) throws {
        let keyCode: CGKeyCode
        var units: [UniChar] = []
        switch character {
        case "\n", "\r\n", "\r":
            keyCode = returnKeyCode
        case "\t":
            keyCode = tabKeyCode
        default:
            keyCode = 0
            units = Array(String(character).utf16)
        }

        for isKeyDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: isKeyDown) else {
                throw DevicesServiceError.macOSSystemCallFailed(localized("Devices.Error.MacOSInputFailed"))
            }
            event.flags = []
            if !units.isEmpty {
                event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
            }
            event.postToPid(processIdentifier)
        }
    }
}
