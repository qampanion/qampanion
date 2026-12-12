//
//  OpenDirectoryAction.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

@MainActor
struct OpenDirectoryAction {
    func callAsFunction(_ value: URL) {
        NSWorkspace.shared.open(value)
    }
}

// MARK: - Environment

private struct OpenDirectoryActionEnvironmentKey: @preconcurrency EnvironmentKey {
    @MainActor static let defaultValue = OpenDirectoryAction()
}

extension EnvironmentValues {
    var openDirectory: OpenDirectoryAction {
        get { self[OpenDirectoryActionEnvironmentKey.self] }
        set { self[OpenDirectoryActionEnvironmentKey.self] = newValue }
    }
}
