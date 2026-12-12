//
//  OpenFinderAction.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

@MainActor
struct OpenFinderAction {
    func callAsFunction(_ value: URL) {
        NSWorkspace.shared.selectFile(value.path, inFileViewerRootedAtPath: "")
    }
}

// MARK: - Environment

private struct OpenFinderActionEnvironmentKey: @preconcurrency EnvironmentKey {
    @MainActor static let defaultValue = OpenFinderAction()
}

extension EnvironmentValues {
    var openFinder: OpenFinderAction {
        get { self[OpenFinderActionEnvironmentKey.self] }
        set { self[OpenFinderActionEnvironmentKey.self] = newValue }
    }
}
