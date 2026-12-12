//
//  AIChatRequest.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct AIChatRequest: Encodable {
    // MARK: Nested Types

    enum CodingKeys: String, CodingKey {
        case model
        case messages
        case responseFormat = "response_format"
    }

    enum Message: Encodable {
        case system(String)
        case user([ContentPart])

        // MARK: Nested Types

        enum CodingKeys: String, CodingKey {
            case role
            case content
        }

        // MARK: Functions

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            switch self {
            case let .system(text):
                try container.encode("system", forKey: .role)
                try container.encode(text, forKey: .content)
            case let .user(parts):
                try container.encode("user", forKey: .role)
                try container.encode(parts, forKey: .content)
            }
        }
    }

    enum ContentPart: Encodable {
        case text(String)
        case imageURL(String)

        // MARK: Nested Types

        enum CodingKeys: String, CodingKey {
            case type
            case text
            case imageURL = "image_url"
        }

        struct ImageURL: Encodable {
            let url: String
        }

        // MARK: Lifecycle

        init(part: AIUserPart) throws {
            switch part {
            case let .text(text):
                self = .text(text)
            case let .image(data, mimeType):
                self = .imageURL("data:\(mimeType);base64,\(data.base64EncodedString())")
            case let .json(value):
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
                self = .text(String(decoding: try encoder.encode(value), as: UTF8.self))
            }
        }

        // MARK: Functions

        func encode(to encoder: Encoder) throws {
            var container = encoder.container(keyedBy: CodingKeys.self)
            switch self {
            case let .text(text):
                try container.encode("text", forKey: .type)
                try container.encode(text, forKey: .text)
            case let .imageURL(url):
                try container.encode("image_url", forKey: .type)
                try container.encode(ImageURL(url: url), forKey: .imageURL)
            }
        }
    }

    struct ResponseFormat: Encodable {
        // MARK: Nested Types

        enum CodingKeys: String, CodingKey {
            case type
            case jsonSchema = "json_schema"
        }

        // MARK: Properties

        let type = "json_schema"
        let jsonSchema: JSONSchema
    }

    struct JSONSchema: Encodable {
        let name: String
        let strict: Bool
        let schema: JSONValue
    }

    // MARK: Properties

    let model: String
    let messages: [Message]
    let responseFormat: ResponseFormat
}
