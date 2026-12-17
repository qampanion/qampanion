//
//  UIElement.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct UIElement: Identifiable, Codable, Hashable, Sendable {
    // MARK: Nested Types

    private enum CodingKeys: String, CodingKey {
        case id, x, y, width, height, type, name, elementDescription, identifier
    }

    // MARK: Properties

    public let id: UUID
    public let x: Double
    public let y: Double
    public let width: Double
    public let height: Double
    public let type: String
    public let name: String
    public let elementDescription: String
    /// The identifier of the element. It is the accessibility identifier on Apple devices and the resource ID on
    /// Android. It is empty when the element has none.
    public let identifier: String

    // MARK: Lifecycle

    /// Creates a UI element.
    ///
    /// - Parameters:
    ///   - id: The unique ID of the element.
    ///   - x: The x coordinate of the element.
    ///   - y: The y coordinate of the element.
    ///   - width: The width of the element.
    ///   - height: The height of the element.
    ///   - type: The type of the element.
    ///   - name: The name of the element.
    ///   - elementDescription: The description of the element.
    ///   - identifier: The identifier of the element. Defaults to an empty string.
    public init(
        id: UUID = UUID(),
        x: Double,
        y: Double,
        width: Double,
        height: Double,
        type: String,
        name: String,
        elementDescription: String,
        identifier: String = "",
    ) {
        self.id = id
        self.x = x
        self.y = y
        self.width = width
        self.height = height
        self.type = type
        self.name = name
        self.elementDescription = elementDescription
        self.identifier = identifier
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        id = try container.decode(UUID.self, forKey: .id)
        x = try container.decode(Double.self, forKey: .x)
        y = try container.decode(Double.self, forKey: .y)
        width = try container.decode(Double.self, forKey: .width)
        height = try container.decode(Double.self, forKey: .height)
        type = try container.decode(String.self, forKey: .type)
        name = try container.decode(String.self, forKey: .name)
        elementDescription = try container.decode(String.self, forKey: .elementDescription)
        identifier = try container.decodeIfPresent(String.self, forKey: .identifier) ?? ""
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
            identifier: identifier,
        )
    }
}
