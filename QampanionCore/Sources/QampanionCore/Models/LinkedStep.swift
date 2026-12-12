//
//  LinkedStep.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct LinkedStep: StepGroup {
    // MARK: Properties

    public let id: UUID
    public var description: String
    public var testCaseID: UUID?
    public var isRequired: Bool

    // MARK: Lifecycle

    public init(
        id: UUID = UUID(),
        description: String,
        testCaseID: UUID?,
        isRequired: Bool,
    ) {
        self.id = id
        self.description = description
        self.testCaseID = testCaseID
        self.isRequired = isRequired
    }
}

// MARK: - LinkedStepGroup + Duplicating

extension LinkedStep: Duplicating {
    func duplicated() -> LinkedStep {
        LinkedStep(
            description: description,
            testCaseID: testCaseID,
            isRequired: isRequired,
        )
    }
}
