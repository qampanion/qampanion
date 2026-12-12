//
//  ResponseComparisonViewModel.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

typealias ResponseComparisonViewModel = QampanionCore.ResponseComparisonParameter

extension ResponseComparisonViewModel {
    var icon: SFSymbol {
        switch comparisonType {
        case .without: .responseComparisonTypeWithout
        case .equal: .responseComparisonTypeEqual
        case .exists: .responseComparisonTypeExists
        }
    }
}
