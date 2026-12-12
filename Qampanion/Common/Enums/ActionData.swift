//
//  ActionData.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

enum ActionData: Hashable {
    case tap(CGPoint)
    case swipe(CGPoint, CGPoint)
    case type(String)
    case wait(_ seconds: Int)

    // MARK: Computed Properties

    var description: LocalizedStringResource {
        switch self {
        case let .tap(point):
            "Common.ActionData.TapDescription_\(point.x.natural.description)_\(point.y.natural.description)"
        case let .swipe(from, to):
            "Common.ActionData.SwipeDescription_\(from.x.natural.description)_\(from.y.natural.description)_\(to.x.natural.description)_\(to.y.natural.description)"
        case let .type(text):
            "Common.ActionData.TypeDescription_\(text)"
        case let .wait(seconds):
            "Common.ActionData.WaitDescription_\(seconds.description)"
        }
    }

    var kind: ActionType.Kind {
        switch self {
        case .tap: .tap
        case .swipe: .swipe
        case .type: .type
        case .wait: .wait
        }
    }
}
