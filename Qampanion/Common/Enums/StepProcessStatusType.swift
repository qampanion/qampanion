//
//  StepProcessStatusType.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

enum StepProcessStatusType: String, Codable, CaseIterable {
    case pending
    case inProgress
    case skipped
    case success
    case failed
    case cancelled
    case selfHealing

    // MARK: Computed Properties

    var color: Color {
        switch self {
        case .pending:
            Color.secondary
        case .inProgress:
            Color.blue
        case .skipped:
            Color.warning
        case .success:
            Color.green
        case .failed:
            Color.error
        case .cancelled:
            Color.secondary
        case .selfHealing:
            Color.purple
        }
    }

    var localizedDescription: LocalizedStringResource {
        switch self {
        case .pending:
            "Common.StepProcessStatus.Pending"
        case .inProgress:
            "Common.StepProcessStatus.InProgress"
        case .skipped:
            "Common.StepProcessStatus.Skipped"
        case .success:
            "Common.StepProcessStatus.Success"
        case .failed:
            "Common.StepProcessStatus.Failed"
        case .cancelled:
            "Common.StepProcessStatus.Cancelled"
        case .selfHealing:
            "Common.StepProcessStatus.SelfHealing"
        }
    }

    // MARK: Lifecycle

    init(from status: TestStatus) {
        switch status {
        case .waiting:
            self = .pending
        case .running:
            self = .inProgress
        case .skipped:
            self = .skipped
        case .passed:
            self = .success
        case .failed:
            self = .failed
        case .cancelled:
            self = .cancelled
        case .selfHealing:
            self = .selfHealing
        }
    }

    // MARK: Content Properties

    var icon: some View {
        switch self {
        case .pending:
            Image(systemName: "clock.fill")
        case .inProgress:
            Image(systemName: "hammer.circle.fill")
        case .skipped:
            Image(systemName: "info.circle.fill")
        case .success:
            Image(systemName: "checkmark.circle.fill")
        case .failed:
            Image(systemName: "xmark.circle.fill")
        case .cancelled:
            Image(systemName: "info.circle.fill")
        case .selfHealing:
            Image(systemName: SFSymbol.selfHealing.name)
        }
    }
}
