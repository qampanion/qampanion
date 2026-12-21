//
//  ConsolePresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

protocol ConsolePresenting: Actor, Sendable {
    func loadLogs(by searchText: String?) async -> ViewState<ConsoleModels.ScreenViewModel>
    func pruneLogs() async
    func copyLogs() async
    func isDevicePreviewAvailable(deviceID: DeviceViewModel.ID?) async -> Bool
}

actor ConsolePresenter: ConsolePresenting {
    // MARK: Properties

    private let logsProvider: LogsProviding

    @StorageWrapper
    private var devices: [Device]

    // MARK: Computed Properties

    private var emptyStateViewModel: EmptyStateViewModel {
        EmptyStateViewModel.empty(
            with: "Scene.Console.EmptyState.Title",
            description: "Scene.Console.EmptyState.Description",
            icon: .symbol(.consoleSidebar, size: 42),
        )
    }

    private var searchEmptyStateViewModel: EmptyStateViewModel {
        EmptyStateViewModel.empty(
            with: "Scene.Console.EmptyState.SearchTitle",
            description: "Scene.Console.EmptyState.SearchDescription",
            icon: .symbol(.search, size: 42),
        )
    }

    // MARK: Lifecycle

    init(logsProvider: LogsProviding, devices: StorageWrapper<[Device]>) {
        self.logsProvider = logsProvider
        self._devices = devices
    }

    // MARK: Functions

    func loadLogs(by searchText: String?) async -> ViewState<ConsoleModels.ScreenViewModel> {
        let logs = await logsProvider.logs

        func icon(for level: LogMessageLevel) -> SFSymbol {
            switch level {
            case .info: .consoleInfo
            case .warning: .consoleWarning
            case .error: .consoleError
            }
        }

        func color(for level: LogMessageLevel) -> Color {
            switch level {
            case .info: .blue
            case .warning: .warning
            case .error: .error
            }
        }

        guard logs.isNotEmpty else {
            return .empty(emptyStateViewModel)
        }

        var logsViewModels = logs.map {
            ConsoleLogCellView.ViewModel(
                id: $0.id,
                date: $0.timestamp.formatted(date: .omitted, time: .standard),
                message: String(localized: $0.message),
                icon: icon(for: $0.level),
                color: color(for: $0.level),
            )
        }

        if let searchText, searchText.isNotEmpty {
            logsViewModels = logsViewModels.filter { log in
                log.message.localizedCaseInsensitiveContains(searchText)
            }

            guard logsViewModels.isNotEmpty else {
                return .empty(searchEmptyStateViewModel)
            }
        }

        let lastNotification = logs.last.map {
            ConsoleModels.NotificationViewModel(
                id: $0.id,
                message: String(localized: $0.message),
                icon: icon(for: $0.level),
                color: color(for: $0.level),
            )
        }

        let initialStats = ConsoleModels.LogMessagesStatsViewModel(infoCount: 0, warningCount: 0, errorCount: 0)
        let stats: ConsoleModels.LogMessagesStatsViewModel = logs.reduce(into: initialStats) { result, log in
            switch log.level {
            case .info: result.infoCount += 1
            case .warning: result.warningCount += 1
            case .error: result.errorCount += 1
            }
        }

        return .default(
            ConsoleModels.ScreenViewModel(
                lastNotification: lastNotification,
                logs: logsViewModels,
                stats: stats,
            )
        )
    }

    func pruneLogs() async {
        await logsProvider.clear()
    }

    func copyLogs() async {
        let logs = await logsProvider.logs
        let text =
            logs
                .map { "[\($0.timestamp.formatted(date: .omitted, time: .standard))] \(String(localized: $0.message))" }
                .joined(separator: "\n")
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
    }

    func isDevicePreviewAvailable(deviceID: DeviceViewModel.ID?) async -> Bool {
        let device = devices.first { $0.id == deviceID }
        return device?.operatingSystem.supportsDevicePreview ?? true
    }
}
