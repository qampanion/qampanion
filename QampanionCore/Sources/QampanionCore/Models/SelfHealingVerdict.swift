//
//  SelfHealingVerdict.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Describes the decision of the AI during self-healing.
public enum SelfHealingVerdict: String, Codable, Hashable, Sendable {
    case update
    case skip
    case terminated
}
