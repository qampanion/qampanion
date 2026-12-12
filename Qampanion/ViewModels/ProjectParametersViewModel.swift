//
//  ProjectParametersViewModel.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct ProjectParametersViewModel: Hashable {
    var environments: [EnvironmentViewModel]
    var aiBaseURL: String
    var aiToken: String
    var aiModel: String
    var isSelfHealingEnabled: Bool
    var selfHealingPrompt: String
    var selfHealingMaxCallsPerTestCase: Int
    var selfHealingMaxCallsPerStep: Int
}
