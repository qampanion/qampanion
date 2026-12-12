//
//  UIElement.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct UIElement: Identifiable, Codable, Hashable, Sendable {
    // MARK: Properties

    public let id: UUID
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double
    public let type: String
    public let name: String
    public let elementDescription: String

    // MARK: Lifecycle

    public init(
        id: UUID = UUID(),
        x: Double,
        y: Double,
        width: Double,
        height: Double,
        type: String,
        name: String,
        elementDescription: String,
    ) {
        self.id = id
        self.x = x
        self.y = y
        self.width = width
        self.height = height
        self.type = type
        self.name = name
        self.elementDescription = elementDescription
    }
}

// MARK: - UIElement + Scaling

extension UIElement {
    func scaled(by scale: Double) -> UIElement {
        UIElement(
            id: id,
            x: x * scale,
            y: y * scale,
            width: width * scale,
            height: height * scale,
            type: type,
            name: name,
            elementDescription: elementDescription,
        )
    }
}
