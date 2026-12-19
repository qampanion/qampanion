//
//  ActionType+Kind.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import QampanionCore

extension ActionType {
    init(
        kind: Kind,
        coordinateX: Int,
        coordinateY: Int,
        elementID: String?,
        elementText: String?,
        fromX: Int,
        fromY: Int,
        toX: Int,
        toY: Int,
        text: String,
        seconds: Double,
    ) throws {
        switch kind {
        case .tap:
            self = .tap(Point(x: coordinateX, y: coordinateY))
        case .tapElement:
            self = .tapElement(try ElementSelector(id: elementID, text: elementText))
        case .longPress:
            self = .longPress(
                Point(x: coordinateX, y: coordinateY),
                try ActionDuration(seconds: seconds, maximum: ActionDuration.maximumLongPressSeconds),
            )
        case .longPressElement:
            self = .longPressElement(
                try ElementSelector(id: elementID, text: elementText),
                try ActionDuration(seconds: seconds, maximum: ActionDuration.maximumLongPressSeconds),
            )
        case .swipe:
            self = .swipe(Point(x: fromX, y: fromY), Point(x: toX, y: toY))
        case .type:
            self = .type(text)
        case .wait:
            self = .wait(try ActionDuration(seconds: seconds))
        case .assertVisible:
            self = .assertVisible(try ElementSelector(id: elementID, text: elementText))
        case .assertNotVisible:
            self = .assertNotVisible(try ElementSelector(id: elementID, text: elementText))
        }
    }
}
