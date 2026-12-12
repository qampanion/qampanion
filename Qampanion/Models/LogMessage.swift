//
//  LogMessage.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct LogMessage: Identifiable {
    let id: UUID
    let timestamp: Date
    let message: LocalizedStringResource
    let level: LogMessageLevel
}
