//
//  DevicePreviewError.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum DevicePreviewError: PresentingError {
    case deviceNotFound
    case deviceNotBooted
    case deviceStatusLoadingFailed(Error)
    case deviceBootFailed(Error)
    case captureDecodingFailed
    case captureFailed(Error)
    case snapshotSizeNotReady
    case actionPerformFailed(Error)

    // MARK: Computed Properties

    var localizedKey: LocalizedStringResource {
        switch self {
        case .deviceNotFound:
            "Scene.DevicePreview.Error.DeviceNotFound"
        case .deviceNotBooted:
            "Scene.DevicePreview.Error.DeviceNotBooted"
        case .captureDecodingFailed:
            "Scene.DevicePreview.Error.CaptureDecodingFailed"
        case .snapshotSizeNotReady:
            "Scene.DevicePreview.Error.SnapshotSizeNotReady"
        case let .deviceStatusLoadingFailed(error),
             let .deviceBootFailed(error),
             let .captureFailed(error),
             let .actionPerformFailed(error):
            "Common.Message_\(error.localizedDescription)"
        }
    }
}
