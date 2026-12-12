//
//  StepSelectionType.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

enum StepSelectionType: Identifiable, Hashable {
    case `default`(UUID)
    case linked(UUID)
    case networkRequest(UUID)
    case script(UUID)

    // MARK: Computed Properties

    var id: UUID {
        switch self {
        case let .default(id): id
        case let .linked(id): id
        case let .networkRequest(id): id
        case let .script(id): id
        }
    }
}
