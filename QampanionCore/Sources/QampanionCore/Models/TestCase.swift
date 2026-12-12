//
//  TestCase.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct TestCase: Identifiable, Codable, Hashable, Sendable {
    // MARK: Properties

    public let id: UUID
    @DefaultCodable<DefaultNow>
    public private(set) var createdDate: Date
    @DefaultCodable<DefaultNow>
    public package(set) var updatedDate: Date
    public var name: String
    public var description: String?
    public var steps: [StepGroupType] = []
    public var parameters: TestCaseParameters
    public var defaultValues: TestCaseDefaultValues
    public var deviceParameters: TestCaseDeviceParameters?

    // MARK: Lifecycle

    public init(
        id: UUID = UUID(),
        createdDate: Date = Date(),
        updatedDate: Date = Date(),
        name: String,
        description: String?,
        steps: [StepGroupType],
        parameters: TestCaseParameters,
        defaultValues: TestCaseDefaultValues,
        deviceParameters: TestCaseDeviceParameters?,
    ) {
        self.id = id
        self.createdDate = createdDate
        self.updatedDate = updatedDate
        self.name = name
        self.description = description
        self.steps = steps
        self.parameters = parameters
        self.defaultValues = defaultValues
        self.deviceParameters = deviceParameters
    }
}

// MARK: - TestCase + Duplicating

extension TestCase: Duplicating {
    public func duplicated() -> TestCase {
        TestCase(
            name: name,
            description: description,
            steps: steps,
            parameters: parameters,
            defaultValues: defaultValues,
            deviceParameters: deviceParameters,
        )
    }
}
