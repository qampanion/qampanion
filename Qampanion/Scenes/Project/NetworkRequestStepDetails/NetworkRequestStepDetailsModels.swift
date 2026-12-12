//
//  NetworkRequestStepDetailsModels.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum NetworkRequestStepDetailsModels {
    struct ScreenViewModel: Hashable {
        let stepDetails: NetworkRequestStepViewModel
        let responseParameters: [ResponseComparisonViewModel]
        let environmentKeys: [String]
    }
}
