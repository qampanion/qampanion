//
//  SnapshotError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum SnapshotError: PresentingError {
    case stepNotFound
    case snapshotLoadingFailed(LocalizedError)

    // MARK: Computed Properties

    var localizedKey: LocalizedStringResource {
        switch self {
        case .stepNotFound:
            "Scene.Snapshot.Errors.StepNotFound"
        case let .snapshotLoadingFailed(error):
            "Common.Message_\(error.localizedDescription)"
        }
    }
}
