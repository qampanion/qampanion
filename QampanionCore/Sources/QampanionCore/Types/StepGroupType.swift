//
//  StepGroupType.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Describes the type of a step in a test case.
public enum StepGroupType: StepGroup {
    case `default`(DefaultStep)
    case linkedSteps(LinkedStep)
    case networkRequest(NetworkRequestStep)
    case script(ScriptStep)

    // MARK: Computed Properties

    public var id: UUID {
        switch self {
        case let .default(item): item.id
        case let .linkedSteps(group): group.id
        case let .networkRequest(step): step.id
        case let .script(step): step.id
        }
    }

    public var description: String {
        switch self {
        case let .default(item): item.description
        case let .linkedSteps(group): group.description
        case let .networkRequest(step): step.description
        case let .script(step): step.description
        }
    }
}

// MARK: - StepGroupType + Codable

extension StepGroupType {
    private enum CodingKeys: String, CodingKey {
        case type
    }

    private enum Kind: String {
        case `default`, linkedSteps, networkRequest, script
    }

    /// Creates the step by decoding it from the decoder.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rawKind = try container.decode(String.self, forKey: .type)

        guard let kind = Kind(rawValue: rawKind) else {
            throw DecodingError.dataCorruptedError(
                forKey: .type,
                in: container,
                debugDescription: "Unknown step type `\(rawKind)`.",
            )
        }

        switch kind {
        case .default:
            self = .default(try DefaultStep(from: decoder))
        case .linkedSteps:
            self = .linkedSteps(try LinkedStep(from: decoder))
        case .networkRequest:
            self = .networkRequest(try NetworkRequestStep(from: decoder))
        case .script:
            self = .script(try ScriptStep(from: decoder))
        }
    }

    /// Encodes the step into the encoder.
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)

        switch self {
        case let .default(step):
            try container.encode(Kind.default.rawValue, forKey: .type)
            try step.encode(to: encoder)
        case let .linkedSteps(step):
            try container.encode(Kind.linkedSteps.rawValue, forKey: .type)
            try step.encode(to: encoder)
        case let .networkRequest(step):
            try container.encode(Kind.networkRequest.rawValue, forKey: .type)
            try step.encode(to: encoder)
        case let .script(step):
            try container.encode(Kind.script.rawValue, forKey: .type)
            try step.encode(to: encoder)
        }
    }
}

// MARK: - StepGroupType + Duplicating

extension StepGroupType: Duplicating {
    public func duplicated() -> Self {
        switch self {
        case let .default(item):
            return .default(item.duplicated())
        case let .linkedSteps(group):
            return .linkedSteps(group.duplicated())
        case let .networkRequest(step):
            return .networkRequest(step.duplicated())
        case let .script(step):
            return .script(step.duplicated())
        }
    }
}
