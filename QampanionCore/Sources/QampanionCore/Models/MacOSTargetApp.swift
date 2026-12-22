//
//  MacOSTargetApp.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import Foundation

/// Describes the macOS app that Qampanion launched last on This Mac.
struct MacOSTargetApp: Codable, Hashable, Sendable {
    let bundleIdentifier: String
    let name: String
    let bundleURL: URL
}
