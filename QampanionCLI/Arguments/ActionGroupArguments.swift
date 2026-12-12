//
//  ActionGroupArguments.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import ArgumentParser
import QampanionCore

struct ActionGroupArguments: ParsableArguments {
    // MARK: Properties

    @Option(name: .long, help: "Type of the action")
    var type: ActionType.Kind

    @Option(name: .customLong("x"), help: "X coordinate for tap action")
    var coordinateX: Int = 0

    @Option(name: .customLong("y"), help: "Y coordinate for tap action")
    var coordinateY: Int = 0

    @Option(name: .long, help: "Start X coordinate for swipe action")
    var fromX: Int = 0

    @Option(name: .long, help: "Start Y coordinate for swipe action")
    var fromY: Int = 0

    @Option(name: .long, help: "End X coordinate for swipe action")
    var toX: Int = 0

    @Option(name: .long, help: "End Y coordinate for swipe action")
    var toY: Int = 0

    @Option(name: .long, help: "Text to type for type action")
    var text: String = ""

    @Option(name: .long, help: "Duration in seconds for wait action")
    var seconds: Int = 0

    // MARK: Functions

    func makeActionType() -> ActionType {
        ActionType(
            kind: type,
            coordinateX: coordinateX,
            coordinateY: coordinateY,
            fromX: fromX,
            fromY: fromY,
            toX: toX,
            toY: toY,
            text: text,
            seconds: seconds,
        )
    }
}
