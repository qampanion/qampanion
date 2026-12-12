//
//  SendNotificationAction.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

@MainActor
struct SendNotificationAction {
    func callAsFunction(_ action: ActionNotificationType) {
        NotificationCenter.default.post(
            name: Notification.Name("Notification.\(action.rawValue)"),
            object: nil,
        )
    }
}

// MARK: - Environment

private struct SendNotificationActionEnvironmentKey: @preconcurrency EnvironmentKey {
    @MainActor
    static let defaultValue = SendNotificationAction()
}

extension EnvironmentValues {
    var sendNotification: SendNotificationAction {
        get { self[SendNotificationActionEnvironmentKey.self] }
        set { self[SendNotificationActionEnvironmentKey.self] = newValue }
    }
}
