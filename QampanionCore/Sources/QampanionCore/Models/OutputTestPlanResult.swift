//
//  OutputTestPlanResult.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct OutputTestPlanResult: Codable, Sendable {
    // MARK: Nested Types

    struct CaseInfo: Codable, Sendable {
        let testCaseID: TestCase.ID
        let name: String
        let status: OutputTestResult.Status
        let duration: TimeInterval
    }

    // MARK: Properties

    let testPlanID: TestPlan.ID
    let testPlanName: String
    let status: OutputTestResult.Status
    let startedAt: Date
    let finishedAt: Date
    let device: OutputTestResult.DeviceInfo
    let app: OutputTestResult.AppInfo?
    let cases: [CaseInfo]
}
