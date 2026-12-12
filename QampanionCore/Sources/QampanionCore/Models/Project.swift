//
//  Project.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct Project: Identifiable, Codable, Hashable, Sendable {
    // MARK: Properties

    public let id: UUID
    public var name: String
    public var description: String?
    public var parameters: ProjectParameters
    public var testCases: [String: TestCase]
    public var testPlans: [String: TestPlan]
    public var updatedDate: Date

    // MARK: Lifecycle

    public init(
        id: UUID = UUID(),
        name: String,
        description: String?,
        parameters: ProjectParameters,
        testCases: [String: TestCase],
        testPlans: [String: TestPlan],
        updatedDate: Date = Date(),
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.parameters = parameters
        self.testCases = testCases
        self.testPlans = testPlans
        self.updatedDate = updatedDate
    }
}
