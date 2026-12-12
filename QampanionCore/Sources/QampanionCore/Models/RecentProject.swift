//
//  RecentProject.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct RecentProject: Identifiable, Hashable, Codable {
    // MARK: Properties

    public let id: UUID
    public var title: String
    public let url: URL
    public let createdAt: Date

    // MARK: Lifecycle

    public init(id: UUID, title: String, url: URL, createdAt: Date) {
        self.id = id
        self.title = title
        self.url = url
        self.createdAt = createdAt
    }

    // MARK: Static Functions

    public static func == (lhs: RecentProject, rhs: RecentProject) -> Bool {
        lhs.url == rhs.url
    }

    // MARK: Functions

    public func hash(into hasher: inout Hasher) {
        hasher.combine(url)
    }
}
