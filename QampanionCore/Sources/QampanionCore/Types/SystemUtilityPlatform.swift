//
//  SystemUtilityPlatform.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Describes the platform that a system tool belongs to.
public enum SystemUtilityPlatform: String, Codable, CaseIterable, Sendable {
    case apple
    case android
    /// Has no tools. Needs macOS privacy permissions for This Mac.
    case macos
}
