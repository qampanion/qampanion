//
//  ActionType+ActionData.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 17.12.2026.
//

import QampanionCore

extension ActionType {
    init(_ actionData: ActionData) throws(ElementSelectorError) {
        switch actionData {
        case let .tap(point):
            self = .tap(Point(from: point))
        case let .tapElement(id, text):
            self = try .tapElement(ElementSelector(id: id, text: text))
        case let .swipe(startPoint, endPoint):
            self = .swipe(Point(from: startPoint), Point(from: endPoint))
        case let .type(text):
            self = .type(text)
        case let .wait(seconds):
            self = .wait(seconds)
        }
    }
}
