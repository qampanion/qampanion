//
//  ProjectMetadata.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct ProjectMetadata: Identifiable, Codable, Hashable, Sendable {
    // MARK: Properties

    public let id: UUID
    public let name: String
    public let description: String?
    public let updatedDate: Date

    // MARK: Lifecycle

    public init(id: UUID = UUID(), name: String, description: String?, updatedDate: Date) {
        self.id = id
        self.name = name
        self.description = description
        self.updatedDate = updatedDate
    }
}
