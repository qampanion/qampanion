//
//  ActionType+ActionData.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 17.12.2026.
//

import QampanionCore

extension ActionType {
    init(_ actionData: ActionData) throws {
        switch actionData {
        case let .tap(point):
            self = .tap(Point(from: point))
        case let .tapElement(id, text):
            self = try .tapElement(ElementSelector(id: id, text: text))
        case let .longPress(point, seconds):
            self = try .longPress(
                Point(from: point),
                ActionDuration(seconds: seconds, maximum: ActionDuration.maximumLongPressSeconds),
            )
        case let .longPressElement(id, text, seconds):
            self = try .longPressElement(
                ElementSelector(id: id, text: text),
                ActionDuration(seconds: seconds, maximum: ActionDuration.maximumLongPressSeconds),
            )
        case let .swipe(startPoint, endPoint):
            self = .swipe(Point(from: startPoint), Point(from: endPoint))
        case let .type(text):
            self = .type(text)
        case let .wait(seconds):
            self = try .wait(ActionDuration(seconds: seconds))
        case let .assertVisible(id, text):
            self = try .assertVisible(ElementSelector(id: id, text: text))
        case let .assertNotVisible(id, text):
            self = try .assertNotVisible(ElementSelector(id: id, text: text))
        }
    }
}
