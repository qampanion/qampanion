//
//  MacOSAccessibilityNode.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import CoreGraphics

/// Holds the raw accessibility values of one UI element and its children.
struct MacOSAccessibilityNode: Hashable, Sendable {
    // MARK: Properties

    /// AXRole, for example "AXButton"; an empty string when missing.
    let role: String
    /// AXSubrole or an empty string.
    let subrole: String
    /// AXRoleDescription or an empty string.
    let roleDescription: String
    /// AXIdentifier or an empty string.
    let identifier: String
    /// AXTitle or an empty string.
    let title: String
    /// AXValue, else AXTitle, of the AXTitleUIElement, or an empty string.
    let titleElementText: String
    /// AXValue when String or NSAttributedString; an empty string for other types and secure fields.
    let value: String
    /// AXDescription or an empty string.
    let nodeDescription: String
    /// AXHelp or an empty string.
    let help: String
    /// AXPlaceholderValue or an empty string.
    let placeholder: String
    /// The frame in global points, or `nil` when AXPosition or AXSize is missing.
    let frame: CGRect?
    /// The child nodes in AX order. The open menus of the app are the last children of the window.
    private(set) var children: [MacOSAccessibilityNode]

    // MARK: Functions

    /// Adds an open menu as the last child. Does nothing when the tree already has the items of the menu,
    /// for example of the context menu of a list.
    mutating func appendMenu(_ menu: MacOSAccessibilityNode) {
        guard !menu.children.contains(where: contains) else {
            return
        }

        children.append(menu)
    }
}

// MARK: - Private Methods

private extension MacOSAccessibilityNode {
    func contains(_ node: MacOSAccessibilityNode) -> Bool {
        children.contains { $0 == node || $0.contains(node) }
    }
}
