//
//  ProjectViewModel.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct ProjectViewModel: Identifiable, Hashable {
    let id: UUID
    var name: String
    var description: String
    var parameters: ProjectParametersViewModel
}
