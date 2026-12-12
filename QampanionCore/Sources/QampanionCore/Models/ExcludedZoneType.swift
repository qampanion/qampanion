//
//  ExcludedZoneType.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import Foundation

/// Describes the scope of an excluded zone.
public enum ExcludedZoneType: String, Codable, Hashable, Sendable {
    /// Applies to one step only.
    case local
    /// Applies as the default to all steps of a test case.
    case global
}
