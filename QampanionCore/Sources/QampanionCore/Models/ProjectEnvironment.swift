//
//  ProjectEnvironment.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct ProjectEnvironment: Identifiable, Codable, Hashable, Sendable {
    // MARK: Properties

    public let id: UUID
    public let key: String
    public let value: String

    // MARK: Lifecycle

    public init(id: UUID, key: String, value: String) {
        self.id = id
        self.key = key
        self.value = value
    }
}
