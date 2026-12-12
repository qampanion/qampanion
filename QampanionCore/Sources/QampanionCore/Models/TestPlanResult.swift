//
//  TestPlanResult.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

public struct TestPlanResult: Hashable, Sendable {
    public let testPlanID: TestPlan.ID
    public internal(set) var status: TestStatus
    public internal(set) var testCasesStatuses: [TestCase.ID: TestResult]
    public internal(set) var lastUpdatedResult: TestResult?
}
