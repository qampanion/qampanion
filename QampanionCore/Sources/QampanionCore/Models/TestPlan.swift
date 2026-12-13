//
//  TestPlan.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct TestPlan: Identifiable, Codable, Hashable, Sendable {
    // MARK: Properties

    public let id: UUID
    @DefaultCodable<DefaultNow>
    public private(set) var createdDate: Date
    @DefaultCodable<DefaultNow>
    public package(set) var updatedDate: Date
    public var name: String
    public var description: String?
    public var testCaseIDs: Set<TestCase.ID>

    // MARK: Lifecycle

    public init(
        id: UUID = UUID(),
        createdDate: Date = Date(),
        updatedDate: Date = Date(),
        name: String,
        description: String?,
        testCaseIDs: Set<TestCase.ID>,
    ) {
        self.id = id
        self.createdDate = createdDate
        self.updatedDate = updatedDate
        self.name = name
        self.description = description
        self.testCaseIDs = testCaseIDs
    }

    // MARK: Functions

    public mutating func update(
        name: String? = nil,
        description: String? = nil,
        testCaseIDs: Set<TestCase.ID>? = nil,
    ) {
        if let name {
            self.name = name
        }

        if let description {
            self.description = description
        }

        if let testCaseIDs {
            self.testCaseIDs = testCaseIDs
        }

        updatedDate = Date().roundedToMilliseconds
    }
}

// MARK: - TestPlan + Codable

/// Adds Codable support to a test plan.
public extension TestPlan {
    private enum CodingKeys: String, CodingKey {
        case id, createdDate, updatedDate, name, description, testCaseIDs
    }

    /// Creates the test plan by decoding it from the decoder.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        _createdDate = try container.decode(DefaultCodable<DefaultNow>.self, forKey: .createdDate)
        _updatedDate = try container.decode(DefaultCodable<DefaultNow>.self, forKey: .updatedDate)
        name = try container.decode(String.self, forKey: .name)
        description = try container.decodeIfPresent(String.self, forKey: .description)
        testCaseIDs = Set(try container.decode([TestCase.ID].self, forKey: .testCaseIDs))
    }

    /// Encodes the test plan into the encoder.
    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(createdDate, forKey: .createdDate)
        try container.encode(updatedDate, forKey: .updatedDate)
        try container.encode(name, forKey: .name)
        try container.encodeIfPresent(description, forKey: .description)
        try container.encode(testCaseIDs.sorted { $0.uuidString < $1.uuidString }, forKey: .testCaseIDs)
    }
}

// MARK: - TestPlan + Duplicating

extension TestPlan: Duplicating {
    public func duplicated() -> TestPlan {
        TestPlan(
            name: name,
            description: description,
            testCaseIDs: testCaseIDs,
        )
    }
}
