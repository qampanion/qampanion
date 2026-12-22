//
//  MacOSAccessibilityNode+UIElements.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 20.12.2026.
//

import CoreGraphics

extension MacOSAccessibilityNode {
    /// Returns the visible UI elements of the tree, root first, in pixels relative to the window frame.
    ///
    /// - Parameters:
    ///   - windowFrame: The frame of the window, in global points.
    ///   - scaleFactor: The number of pixels in one point.
    /// - Returns: The window element first, then the visible descendants in depth-first order.
    func makeUIElements(in windowFrame: CGRect, scaleFactor: Int) -> [UIElement] {
        let scale = Double(scaleFactor)
        let root = UIElement(
            x: 0,
            y: 0,
            width: windowFrame.width * scale,
            height: windowFrame.height * scale,
            type: "Window",
            name: normalized(title),
            elementDescription: normalized(roleDescription),
            identifier: identifier,
        )

        var elements = [root]
        for child in children {
            child.appendUIElements(to: &elements, windowFrame: windowFrame, clip: windowFrame, scale: scale)
        }
        return elements
    }
}

// MARK: - Private Methods

private extension MacOSAccessibilityNode {
    var name: String {
        let nameCandidates = [
            title,
            titleElementText,
            nodeDescription,
            hasTextValueName ? value : "",
            hasPlaceholderName ? placeholder : "",
        ]
        return nameCandidates.lazy.map(normalized).first { !$0.isEmpty } ?? ""
    }

    var hasTextValueName: Bool {
        role == "AXStaticText" || role == "AXHeading"
    }

    var hasPlaceholderName: Bool {
        ["AXTextField", "AXComboBox", "AXDateField", "AXTimeField"].contains(role)
    }

    var typeName: String {
        role.hasPrefix("AX") ? String(role.dropFirst(2)) : role
    }

    func appendUIElements(to elements: inout [UIElement], windowFrame: CGRect, clip: CGRect, scale: Double) {
        if let frame {
            let visibleFrame = frame.intersection(clip)
            if !visibleFrame.isEmpty {
                elements.append(makeUIElement(visibleFrame: visibleFrame, windowFrame: windowFrame, scale: scale))
            }
        }

        let childClip = role == "AXScrollArea" ? frame.map { clip.intersection($0) } ?? clip : clip
        for child in children {
            child.appendUIElements(to: &elements, windowFrame: windowFrame, clip: childClip, scale: scale)
        }
    }

    /// Trims the text, collapses whitespace and cuts the text to 500 characters.
    func normalized(_ text: String) -> String {
        let words = text.split(whereSeparator: \.isWhitespace)
        return String(words.joined(separator: " ").prefix(500))
    }

    func makeUIElement(visibleFrame: CGRect, windowFrame: CGRect, scale: Double) -> UIElement {
        let name = name
        let descriptionCandidates = [
            normalized(nodeDescription),
            normalized(value),
        ].filter { $0 != name } + [normalized(help), normalized(roleDescription)]

        return UIElement(
            x: (visibleFrame.minX - windowFrame.minX) * scale,
            y: (visibleFrame.minY - windowFrame.minY) * scale,
            width: visibleFrame.width * scale,
            height: visibleFrame.height * scale,
            type: typeName,
            name: name,
            elementDescription: descriptionCandidates.first { !$0.isEmpty } ?? "",
            identifier: identifier,
        )
    }
}
