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
        fromX: Int,
        fromY: Int,
        toX: Int,
        toY: Int,
        text: String,
        seconds: Int,
    ) {
        switch kind {
        case .tap:
            self = .tap(Point(x: coordinateX, y: coordinateY))
        case .swipe:
            self = .swipe(Point(x: fromX, y: fromY), Point(x: toX, y: toY))
        case .type:
            self = .type(text)
        case .wait:
            self = .wait(seconds)
        }
    }
}
