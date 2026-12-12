//
//  StepDetailsModels.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

enum StepDetailsModels {
    enum UpdateParameterType {
        case description(String)
        case snapshotThreshold(Int)
        case requiredExecution(Bool)
    }
}
