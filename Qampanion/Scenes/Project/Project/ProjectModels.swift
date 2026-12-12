//
//  ProjectModels.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum ProjectModels {
    struct TestResult {
        var status: ProjectStatusView.Status
        var isProcessing: Bool
        var reportURL: URL?
    }

    enum ExecutionTarget: Hashable {
        case testCase(UUID)
        case testPlan(UUID)
    }

    struct Report: Equatable, Sendable {
        let target: ExecutionTarget
        let url: URL
    }

    struct ConflictAlert: Identifiable, Hashable, Sendable {
        let id = UUID()
    }
}
