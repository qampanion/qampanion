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
    case longPress(CGPoint, seconds: Double)
    case longPressElement(id: String, text: String, seconds: Double)
    case swipe(CGPoint, CGPoint)
    case type(String)
    case wait(_ seconds: Double)
    case assertVisible(id: String, text: String)
    case assertNotVisible(id: String, text: String)

    // MARK: Computed Properties

    var description: LocalizedStringResource {
        switch self {
        case let .tap(point):
            "Common.ActionData.TapDescription_\(point.x.natural.description)_\(point.y.natural.description)"
        case let .tapElement(id, text):
            "Common.ActionData.TapElementDescription_\(elementSummary(id: id, text: text))"
        case let .longPress(point, seconds):
            """
            Common.ActionData.LongPressDescription_\(point.x.natural.description)_\(point.y.natural.description)_\
            \(seconds.shortDescription)
            """
        case let .longPressElement(id, text, seconds):
            """
            Common.ActionData.LongPressElementDescription_\(elementSummary(id: id, text: text))_\
            \(seconds.shortDescription)
            """
        case let .swipe(from, to):
            "Common.ActionData.SwipeDescription_\(from.x.natural.description)_\(from.y.natural.description)_\(to.x.natural.description)_\(to.y.natural.description)"
        case let .type(text):
            "Common.ActionData.TypeDescription_\(text)"
        case let .wait(seconds):
            "Common.ActionData.WaitDescription_\(seconds.shortDescription)"
        case let .assertVisible(id, text):
            "Common.ActionData.AssertVisibleDescription_\(elementSummary(id: id, text: text))"
        case let .assertNotVisible(id, text):
            "Common.ActionData.AssertNotVisibleDescription_\(elementSummary(id: id, text: text))"
        }
    }

    var kind: ActionType.Kind {
        switch self {
        case .tap: .tap
        case .tapElement: .tapElement
        case .longPress: .longPress
        case .longPressElement: .longPressElement
        case .swipe: .swipe
        case .type: .type
        case .wait: .wait
        case .assertVisible: .assertVisible
        case .assertNotVisible: .assertNotVisible
        }
    }

    // MARK: Lifecycle

    init(_ action: Action) {
        switch action.type {
        case let .tap(point):
            self = .tap(point.cgPoint)
        case let .tapElement(selector):
            self = .tapElement(id: selector.id ?? "", text: selector.text ?? "")
        case let .longPress(point, duration):
            self = .longPress(point.cgPoint, seconds: duration.seconds)
        case let .longPressElement(selector, duration):
            self = .longPressElement(id: selector.id ?? "", text: selector.text ?? "", seconds: duration.seconds)
        case let .swipe(startPoint, endPoint):
            self = .swipe(startPoint.cgPoint, endPoint.cgPoint)
        case let .type(text):
            self = .type(text)
        case let .wait(duration):
            self = .wait(duration.seconds)
        case let .assertVisible(selector):
            self = .assertVisible(id: selector.id ?? "", text: selector.text ?? "")
        case let .assertNotVisible(selector):
            self = .assertNotVisible(id: selector.id ?? "", text: selector.text ?? "")
        }
    }
}

// MARK: - Private Methods

private extension ActionData {
    func elementSummary(id: String, text: String) -> String {
        [
            id.isEmpty ? nil : String(localized: "Common.ActionData.TapElementCriteria_id_\(id)"),
            text.isEmpty ? nil : String(localized: "Common.ActionData.TapElementCriteria_text_\(text)"),
        ]
        .compactMap(\.self)
        .joined(separator: ", ")
    }
}
