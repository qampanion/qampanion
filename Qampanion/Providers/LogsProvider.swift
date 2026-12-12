//
//  LogsProvider.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

protocol LogsProviding: Actor, Sendable {
    var logs: [LogMessage] { get async }

    func push(_ level: LogMessageLevel, message: LocalizedStringResource) async
    func clear() async
}

final actor LogsProvider: LogsProviding {
    // MARK: Properties

    private(set) var logs: [LogMessage] = []

    // MARK: Functions

    func push(_ level: LogMessageLevel, message: LocalizedStringResource) async {
        guard logs.last?.message != message else {
            return
        }

        logs.append(LogMessage(id: UUID(), timestamp: Date(), message: message, level: level))
    }

    func clear() async {
        logs.removeAll()
    }
}
