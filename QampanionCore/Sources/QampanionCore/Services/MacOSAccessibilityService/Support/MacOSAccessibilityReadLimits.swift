//
//  MacOSAccessibilityReadLimits.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

struct MacOSAccessibilityReadLimits {
    let maxDepth: Int
    let maxNodeCount: Int
    let deadline: ContinuousClock.Instant
}
