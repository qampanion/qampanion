//
//  UpdateActionCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct UpdateActionCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "update-action",
        abstract: "Update an existing action in a step",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "ID of the test case")
    var testCaseID: UUID

    @Option(name: .long, help: "ID of the step containing the action")
    var stepID: UUID

    @Option(name: .long, help: "ID of the action to update")
    var actionID: UUID

    @Option(name: .long, help: "New description of the action")
    var description: String?

    @Option(name: .long, help: "New type of the action")
    var type: ActionType.Kind?

    @Option(name: .customLong("x"), help: "X coordinate for tap and longPress actions")
    var coordinateX: Int?

    @Option(name: .customLong("y"), help: "Y coordinate for tap and longPress actions")
    var coordinateY: Int?

    @Option(name: .long, help: "Element identifier or regex for element actions")
    var elementID: String?

    @Option(name: .long, help: "Element text or regex for element actions")
    var elementText: String?

    @Option(name: .long, help: "Start X coordinate for swipe action")
    var fromX: Int?

    @Option(name: .long, help: "Start Y coordinate for swipe action")
    var fromY: Int?

    @Option(name: .long, help: "End X coordinate for swipe action")
    var toX: Int?

    @Option(name: .long, help: "End Y coordinate for swipe action")
    var toY: Int?

    @Option(name: .long, help: "Text to type for type action")
    var text: String?

    @Option(
        name: .long,
        help: "Duration in seconds (0 or more, fractions allowed) for wait, longPress and longPressElement actions",
    )
    var seconds: Double?

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    mutating func validate() throws {
        if description == nil, type == nil,
           coordinateX == nil, coordinateY == nil, elementID == nil, elementText == nil,
           fromX == nil, fromY == nil, toX == nil, toY == nil, text == nil, seconds == nil {
            throw ValidationError(
                "Nothing to update. Pass at least one of: --description, --type, "
                    + "--x, --y, --element-id, --element-text, --from-x, --from-y, --to-x, --to-y, "
                    + "--text, --seconds."
            )
        }
    }

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let url = projectArguments.url
        var project = try await projectManager.load(at: url)

        var testCase = try project.testCase(id: testCaseID)

        let (stepIndex, defaultStep) = try testCase.defaultStep(withID: stepID)
        var step = defaultStep
        let actionIndex = try step.actionIndex(of: actionID, in: stepID)

        var action = step.actions[actionIndex]

        if let description {
            action.description = description
        }

        if type != nil {
            try applyTypeUpdate(to: &action)
        } else {
            try applyFieldUpdates(to: &action)
        }

        step.actions[actionIndex] = action
        testCase.steps[stepIndex] = .default(step)
        try await project.save(testCase: testCase, using: projectManager, at: url)

        try console.output(action, arguments: jsonArguments) {
            "\(action.id) | \(action.description) | \(action.type.description)"
        }
    }
}

private extension UpdateActionCommand {
    func applyTypeUpdate(to action: inout Action) throws {
        guard let type else { return }

        action.type = try ActionType(
            kind: type,
            coordinateX: coordinateX ?? 0,
            coordinateY: coordinateY ?? 0,
            elementID: elementID,
            elementText: elementText,
            fromX: fromX ?? 0,
            fromY: fromY ?? 0,
            toX: toX ?? 0,
            toY: toY ?? 0,
            text: text ?? "",
            seconds: seconds ?? 0,
        )
    }

    func applyFieldUpdates(to action: inout Action) throws {
        switch action.type {
        case .tap(let point):
            action.type = .tap(Point(x: coordinateX ?? point.x, y: coordinateY ?? point.y))
        case .tapElement(let selector):
            action.type = .tapElement(
                try ElementSelector(
                    id: elementID ?? selector.id,
                    text: elementText ?? selector.text,
                )
            )
        case .longPress(let point, let duration):
            action.type = .longPress(
                Point(x: coordinateX ?? point.x, y: coordinateY ?? point.y),
                try ActionDuration(
                    seconds: seconds ?? duration.seconds,
                    maximum: ActionDuration.maximumLongPressSeconds,
                ),
            )
        case .longPressElement(let selector, let duration):
            action.type = .longPressElement(
                try ElementSelector(id: elementID ?? selector.id, text: elementText ?? selector.text),
                try ActionDuration(
                    seconds: seconds ?? duration.seconds,
                    maximum: ActionDuration.maximumLongPressSeconds,
                ),
            )
        case .swipe(let from, let toPoint):
            let newFrom = Point(x: fromX ?? from.x, y: fromY ?? from.y)
            let newTo = Point(x: toX ?? toPoint.x, y: toY ?? toPoint.y)
            action.type = .swipe(newFrom, newTo)
        case .type(let textValue):
            action.type = .type(text ?? textValue)
        case .wait(let duration):
            action.type = .wait(try ActionDuration(seconds: seconds ?? duration.seconds))
        case .assertVisible(let selector):
            action.type = .assertVisible(
                try ElementSelector(id: elementID ?? selector.id, text: elementText ?? selector.text)
            )
        case .assertNotVisible(let selector):
            action.type = .assertNotVisible(
                try ElementSelector(id: elementID ?? selector.id, text: elementText ?? selector.text)
            )
        }
    }
}
