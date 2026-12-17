//
//  ActionViewModel.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct ActionViewModel: Identifiable, Hashable, Sendable {
    // MARK: Properties

    let id: UUID
    var description: String
    var data: ActionData

    // MARK: Computed Properties

    var icon: SFSymbol {
        switch data {
        case .tap: .actionTypeTap
        case .tapElement: .actionTypeTapElement
        case .swipe: .actionTypeSwipe
        case .type: .actionTypeEnterText
        case .wait: .actionTypeExpectation
        }
    }
}
