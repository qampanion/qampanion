//
//  DevicePreviewModels.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

enum DevicePreviewModels {
    enum PreviewState: Sendable, Equatable {
        case noDevice(EmptyStateViewModel)
        case shutdown(EmptyStateViewModel)
        case ready
    }

    struct ScreenViewModel: Sendable, Equatable {
        let state: PreviewState
        let deviceName: String?
    }
}
