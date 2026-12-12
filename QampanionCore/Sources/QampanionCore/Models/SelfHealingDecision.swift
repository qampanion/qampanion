//
//  SelfHealingDecision.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct SelfHealingDecision: Equatable, Sendable {
    let verdict: SelfHealingVerdict
    let reason: String
    let useActualSnapshot: Bool?
    let currentStepActions: [Action]?
    let previousStepActions: [Action]?
    let usage: AIUsage?
}
