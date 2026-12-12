//
//  ConsoleModels.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum ConsoleModels {
    struct ScreenViewModel {
        let lastNotification: NotificationViewModel?
        let logs: [ConsoleLogCellView.ViewModel]
        let stats: LogMessagesStatsViewModel
    }

    struct NotificationViewModel: Identifiable, Hashable {
        let id: UUID
        let message: String
        let icon: SFSymbol
        let color: Color
    }

    struct LogMessagesStatsViewModel {
        var infoCount: Int
        var warningCount: Int
        var errorCount: Int
    }
}
