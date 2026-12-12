//
//  LinkedStepViewModel.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct LinkedStepViewModel: Identifiable, Hashable {
    let id: UUID
    var description: String
    var linkedTestCase: NameViewModel?
    var isRequired: Bool
}
