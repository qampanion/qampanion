//
//  MacOSWindow.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import CoreGraphics

/// Describes one window of a macOS app.
struct MacOSWindow: Hashable, Sendable {
    /// The window server ID (`kCGWindowNumber`).
    let id: CGWindowID
    let processIdentifier: pid_t
    /// The frame in global points. The origin is the top-left corner of the main display.
    let frame: CGRect
}
