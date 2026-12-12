//
//  ResponseComparisonTypeKind+Localized.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import QampanionCore
import SwiftUI

extension ResponseComparisonType.Kind {
    var localizedName: LocalizedStringResource {
        switch self {
        case .without:
            LocalizedStringResource("Component.ResponseComparisonCell.KindWithout")
        case .equal:
            LocalizedStringResource("Component.ResponseComparisonCell.KindEqual")
        case .exists:
            LocalizedStringResource("Component.ResponseComparisonCell.KindExists")
        }
    }
}
