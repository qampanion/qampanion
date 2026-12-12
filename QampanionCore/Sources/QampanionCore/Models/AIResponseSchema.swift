//
//  AIResponseSchema.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct AIResponseSchema: Hashable, Sendable {
    // MARK: Properties

    public let name: String
    public let schema: JSONValue

    // MARK: Lifecycle

    public init(name: String, schema: JSONValue) {
        self.name = name
        self.schema = schema
    }
}
