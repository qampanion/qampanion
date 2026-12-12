//
//  SelfHealingAttempt.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct SelfHealingAttempt: Encodable, Sendable {
    let verdict: SelfHealingVerdict
    let reason: String
    var changes: [String] = []
}
