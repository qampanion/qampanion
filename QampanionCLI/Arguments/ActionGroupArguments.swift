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

    @Option(name: .customLong("x"), help: "X coordinate for tap and longPress actions")
    var coordinateX: Int = 0

    @Option(name: .customLong("y"), help: "Y coordinate for tap and longPress actions")
    var coordinateY: Int = 0

    @Option(name: .long, help: "Element identifier or regex for element actions")
    var elementID: String = ""

    @Option(name: .long, help: "Element text or regex for element actions")
    var elementText: String = ""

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

    @Option(
        name: .long,
        help: "Duration in seconds (0 or more, fractions allowed) for wait, longPress and longPressElement actions",
    )
    var seconds: Double = 0

    // MARK: Functions

    func makeActionType() throws -> ActionType {
        try ActionType(
            kind: type,
            coordinateX: coordinateX,
            coordinateY: coordinateY,
            elementID: elementID,
            elementText: elementText,
            fromX: fromX,
            fromY: fromY,
            toX: toX,
            toY: toY,
            text: text,
            seconds: seconds,
        )
    }
}
