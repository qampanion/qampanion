//
//  LinkedStepDetailsModels.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum LinkedStepDetailsModels {
    struct ScreenViewModel: Hashable {
        let testCases: [NameViewModel]
        let stepDetails: LinkedStepViewModel?
    }
}
