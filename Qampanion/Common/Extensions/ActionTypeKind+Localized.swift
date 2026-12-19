//
//  ActionTypeKind+Localized.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import QampanionCore
import SwiftUI

extension ActionType.Kind {
    var localizedName: LocalizedStringResource {
        switch self {
        case .tap:
            LocalizedStringResource("Common.ActionType.Tap")
        case .tapElement:
            LocalizedStringResource("Common.ActionType.TapElement")
        case .longPress:
            LocalizedStringResource("Common.ActionType.LongPress")
        case .longPressElement:
            LocalizedStringResource("Common.ActionType.LongPressElement")
        case .swipe:
            LocalizedStringResource("Common.ActionType.Swipe")
        case .type:
            LocalizedStringResource("Common.ActionType.Type")
        case .wait:
            LocalizedStringResource("Common.ActionType.Wait")
        case .assertVisible:
            LocalizedStringResource("Common.ActionType.AssertVisible")
        case .assertNotVisible:
            LocalizedStringResource("Common.ActionType.AssertNotVisible")
        }
    }
}
