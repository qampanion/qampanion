//
//  TestCaseDetailsModels.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum TestCaseDetailsModels {
    enum StepCellType: Identifiable, Hashable {
        case `default`(DefaultStepCellView.ViewModel)
        case linked(LinkedStepCellView.ViewModel)
        case networkRequest(NetworkRequestStepCellView.ViewModel)
        case script(ScriptStepCellView.ViewModel)

        // MARK: Computed Properties

        var id: UUID {
            switch self {
            case let .default(viewModel): viewModel.id
            case let .linked(viewModel): viewModel.id
            case let .networkRequest(viewModel): viewModel.id
            case let .script(viewModel): viewModel.id
            }
        }
    }

    enum CreatingStepType {
        case `default`
        case linked
        case networkRequest
        case script
    }
}
