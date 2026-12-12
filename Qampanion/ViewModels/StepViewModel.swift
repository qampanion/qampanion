//
//  StepViewModel.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct StepViewModel: Identifiable, Equatable {
    let id: UUID
    var description: String
    let snapshot: Image?
    var snapshotThreshold: Int
    var isRequired: Bool
}
