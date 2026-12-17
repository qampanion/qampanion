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
    case tapElement(id: String, text: String)
    case swipe(CGPoint, CGPoint)
    case type(String)
    case wait(_ seconds: Int)

    // MARK: Computed Properties

    var description: LocalizedStringResource {
        switch self {
        case let .tap(point):
            "Common.ActionData.TapDescription_\(point.x.natural.description)_\(point.y.natural.description)"
        case .tapElement:
            "Common.ActionData.TapElementDescription_\(tapElementSummary)"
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
        case .tapElement: .tapElement
        case .swipe: .swipe
        case .type: .type
        case .wait: .wait
        }
    }

    private var tapElementSummary: String {
        guard case let .tapElement(id, text) = self else { return "" }

        return [
            id.isEmpty ? nil : String(localized: "Common.ActionData.TapElementCriteria_id_\(id)"),
            text.isEmpty ? nil : String(localized: "Common.ActionData.TapElementCriteria_text_\(text)"),
        ]
        .compactMap(\.self)
        .joined(separator: ", ")
    }

    // MARK: Lifecycle

    init(_ action: Action) {
        switch action.type {
        case let .tap(point):
            self = .tap(point.cgPoint)
        case let .tapElement(selector):
            self = .tapElement(id: selector.id ?? "", text: selector.text ?? "")
        case let .swipe(startPoint, endPoint):
            self = .swipe(startPoint.cgPoint, endPoint.cgPoint)
        case let .type(text):
            self = .type(text)
        case let .wait(seconds):
            self = .wait(seconds)
        }
    }
}
