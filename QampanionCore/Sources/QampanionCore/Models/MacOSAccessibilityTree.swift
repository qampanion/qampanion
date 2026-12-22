//
//  MacOSAccessibilityTree.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

/// Holds the accessibility tree of one window.
struct MacOSAccessibilityTree: Hashable, Sendable {
    /// The window element.
    let root: MacOSAccessibilityNode
    /// Is `false` when a limit or an unanswered AX call cut the read.
    let isComplete: Bool
}
