//
//  SnapshotVisualEditorError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum SnapshotVisualEditorError: PresentingError {
    case loadingFailed(LocalizedError)

    // MARK: Computed Properties

    var localizedKey: LocalizedStringResource {
        switch self {
        case .loadingFailed:
            "Scene.SnapshotVisualEditor.Error.LoadingFailed"
        }
    }
}
