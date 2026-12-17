//
//  Action.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct Action: Identifiable, Hashable, Sendable {
    // MARK: Properties

    public let id: UUID
    public var type: ActionType
    public var description: String

    // MARK: Computed Properties

    public var combinedDescription: String {
        "\(description) (\(type.description))"
    }

    // MARK: Lifecycle

    public init(id: UUID = UUID(), type: ActionType, description: String) {
        self.id = id
        self.type = type
        self.description = description
    }
}

// MARK: - Action + Codable

extension Action: Codable {
    private enum CodingKeys: String, CodingKey {
        case id, description, type, point, from, to, text, seconds, elementID, elementText
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        description = try container.decode(String.self, forKey: .description)

        let rawKind = try container.decode(String.self, forKey: .type)

        guard let kind = ActionType.Kind(rawValue: rawKind) else {
            throw DecodingError.dataCorruptedError(
                forKey: .type,
                in: container,
                debugDescription: "Unknown action type `\(rawKind)`.",
            )
        }

        switch kind {
        case .tap:
            type = .tap(try container.decode(Point.self, forKey: .point))
        case .tapElement:
            let elementID = try container.decodeIfPresent(String.self, forKey: .elementID)
            let elementText = try container.decodeIfPresent(String.self, forKey: .elementText)

            do throws(ElementSelectorError) {
                type = .tapElement(try ElementSelector(id: elementID, text: elementText))
            } catch {
                let key: CodingKeys = switch error {
                case .missingCriteria:
                    .elementID
                case let .nestedQuantifiers(pattern):
                    pattern == elementID ? .elementID : .elementText
                }

                throw DecodingError.dataCorruptedError(
                    forKey: key,
                    in: container,
                    debugDescription: "Invalid element selector: \(error.localizedDescription)",
                )
            }
        case .swipe:
            type = .swipe(
                try container.decode(Point.self, forKey: .from),
                try container.decode(Point.self, forKey: .to),
            )
        case .type:
            type = .type(try container.decode(String.self, forKey: .text))
        case .wait:
            type = .wait(try container.decode(Int.self, forKey: .seconds))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(description, forKey: .description)
        try container.encode(type.kind.rawValue, forKey: .type)

        switch type {
        case let .tap(point):
            try container.encode(point, forKey: .point)
        case let .tapElement(selector):
            try container.encodeIfPresent(selector.id, forKey: .elementID)
            try container.encodeIfPresent(selector.text, forKey: .elementText)
        case let .swipe(from, to):
            try container.encode(from, forKey: .from)
            try container.encode(to, forKey: .to)
        case let .type(text):
            try container.encode(text, forKey: .text)
        case let .wait(seconds):
            try container.encode(seconds, forKey: .seconds)
        }
    }
}

// MARK: - Action + Duplicating

extension Action: Duplicating {
    public func duplicated() -> Action {
        Action(type: type, description: description)
    }
}
