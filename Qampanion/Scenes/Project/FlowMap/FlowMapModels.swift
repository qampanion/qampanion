//
//  FlowMapModels.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

enum FlowMapModels {
    enum Mode: Sendable, Hashable {
        case list
        case canvas
    }

    enum PreviewMode: String, CaseIterable, Identifiable, Sendable {
        case expected
        case actual
        case diff

        // MARK: Computed Properties

        var id: String { rawValue }
    }

    struct PreviewChoice: Sendable, Equatable {
        let mismatchID: UUID
        let hasActual: Bool
    }

    struct RunState: Sendable {
        var statuses: [String: StepProcessStatusType]
        var previewChoices: [String: PreviewChoice]
    }

    struct Warning: Sendable, Identifiable {
        let id: Int
        let title: LocalizedStringResource
        let subtitle: LocalizedStringResource
    }

    struct ScreenViewModel: Sendable {
        let title: String
        let description: String
        let healthCheck: TestCaseHealthCheckViewModel?
        let nodes: [FlowNode]
        let layout: FlowLayoutResult
        let warnings: [Warning]
    }
}
