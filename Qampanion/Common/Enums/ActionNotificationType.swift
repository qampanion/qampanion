//
//  ActionNotificationType.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

@MainActor
enum ActionNotificationType: String {
    case projectWasUpdated
    case projectWasReloaded
    case dependenciesWereUpdated
    case activeDeviceWasUpdated
    case devicesWereUpdated
    case testCaseWasUpdated
    case testCaseWasDeleted
    case testPlanWasUpdated
    case testPlanWasDeleted
    case stepWasDeleted
    case stepWasUpdated
    case testExecutionWasStarted
    case testExecutionResultWasUpdated
    case testExecutionWasFinished
    case testCaseDefaultValuesWereUpdated

    case runProjectRequested
    case stopProjectRequested
    case toggleConsoleRequested
    case openSettingsRequested
    case closeProjectRequested

    // MARK: Computed Properties

    var publisher: NotificationCenter.Publisher {
        NotificationCenter.default.publisher(for: Notification.Name("Notification.\(rawValue)"))
    }

    // MARK: Static Functions

    static func push(with name: Self) {
        NotificationCenter.default.post(name: Notification.Name("Notification.\(name.rawValue)"), object: nil)
    }
}
