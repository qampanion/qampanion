//
//  ScriptStepViewModel.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct ScriptStepViewModel: Identifiable, Hashable {
    let id: UUID
    var description: String
    var script: String
    var isRequired: Bool
}
