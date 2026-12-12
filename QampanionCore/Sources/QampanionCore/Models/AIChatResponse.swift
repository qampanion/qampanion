//
//  AIChatResponse.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct AIChatResponse: Decodable {
    // MARK: Nested Types

    struct Usage: Decodable {
        // MARK: Nested Types

        enum CodingKeys: String, CodingKey {
            case promptTokens = "prompt_tokens"
            case completionTokens = "completion_tokens"
            case totalTokens = "total_tokens"
            case cost
        }

        // MARK: Properties

        let promptTokens: Int?
        let completionTokens: Int?
        let totalTokens: Int?
        let cost: Double?

        // MARK: Lifecycle

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            promptTokens = (try? container.decodeIfPresent(Int.self, forKey: .promptTokens)) ?? nil
            completionTokens = (try? container.decodeIfPresent(Int.self, forKey: .completionTokens)) ?? nil
            totalTokens = (try? container.decodeIfPresent(Int.self, forKey: .totalTokens)) ?? nil
            cost = (try? container.decodeIfPresent(Double.self, forKey: .cost)) ?? nil
        }
    }

    struct Choice: Decodable {
        let message: ResponseMessage?
    }

    struct ResponseMessage: Decodable {
        let content: String?
        let refusal: String?
    }

    // MARK: Properties

    let choices: [Choice]?
    let usage: Usage?
}
