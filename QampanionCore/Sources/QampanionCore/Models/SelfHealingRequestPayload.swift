//
//  SelfHealingRequestPayload.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import CoreGraphics
import Foundation

enum SelfHealingRequestPayload {
    struct StepPayload: Encodable, Sendable {
        // MARK: Nested Types

        struct ActionPayload: Encodable, Sendable {
            // MARK: Properties

            let type: String
            let x: Int?
            let y: Int?
            let toX: Int?
            let toY: Int?
            let text: String?
            let seconds: Double?
            let elementID: String?
            let elementText: String?
            let description: String

            // MARK: Lifecycle

            init(action: Action) {
                description = action.description

                switch action.type {
                case let .tap(point):
                    type = "tap"
                    x = point.x
                    y = point.y
                    toX = nil
                    toY = nil
                    text = nil
                    seconds = nil
                    elementID = nil
                    elementText = nil
                case let .tapElement(selector):
                    type = "tapElement"
                    x = nil
                    y = nil
                    toX = nil
                    toY = nil
                    text = nil
                    seconds = nil
                    elementID = selector.id
                    elementText = selector.text
                case let .longPress(point, duration):
                    type = "longPress"
                    x = point.x
                    y = point.y
                    toX = nil
                    toY = nil
                    text = nil
                    seconds = duration.seconds
                    elementID = nil
                    elementText = nil
                case let .longPressElement(selector, duration):
                    type = "longPressElement"
                    x = nil
                    y = nil
                    toX = nil
                    toY = nil
                    text = nil
                    seconds = duration.seconds
                    elementID = selector.id
                    elementText = selector.text
                case let .swipe(from, to):
                    type = "swipe"
                    x = from.x
                    y = from.y
                    toX = to.x
                    toY = to.y
                    text = nil
                    seconds = nil
                    elementID = nil
                    elementText = nil
                case let .type(value):
                    type = "type"
                    x = nil
                    y = nil
                    toX = nil
                    toY = nil
                    text = value
                    seconds = nil
                    elementID = nil
                    elementText = nil
                case let .wait(duration):
                    type = "wait"
                    x = nil
                    y = nil
                    toX = nil
                    toY = nil
                    text = nil
                    seconds = duration.seconds
                    elementID = nil
                    elementText = nil
                case let .assertVisible(selector):
                    type = "assertVisible"
                    x = nil
                    y = nil
                    toX = nil
                    toY = nil
                    text = nil
                    seconds = nil
                    elementID = selector.id
                    elementText = selector.text
                case let .assertNotVisible(selector):
                    type = "assertNotVisible"
                    x = nil
                    y = nil
                    toX = nil
                    toY = nil
                    text = nil
                    seconds = nil
                    elementID = selector.id
                    elementText = selector.text
                }
            }
        }

        struct ExcludedZonePayload: Encodable, Sendable {
            // MARK: Properties

            let description: String
            let x: Int
            let y: Int
            let width: Int
            let height: Int

            // MARK: Lifecycle

            init(zone: ExcludedZone) {
                description = zone.description
                x = Int(zone.position.x)
                y = Int(zone.position.y)
                width = Int(zone.size.width)
                height = Int(zone.size.height)
            }
        }

        // MARK: Properties

        let description: String
        let actions: [ActionPayload]
        let excludedZones: [ExcludedZonePayload]

        // MARK: Lifecycle

        init(step: Step) {
            description = step.description
            actions = step.actions.map(ActionPayload.init)
            excludedZones = step.excludedZones.filter(\.isEnabled).map(ExcludedZonePayload.init)
        }
    }

    struct Screen: Encodable, Sendable {
        // MARK: Properties

        let width: Int
        let height: Int
        let unit = "pixel"
        let imageDownscale: Int

        // MARK: Lifecycle

        init(size: CGSize, imageDownscale: Int) {
            width = Int(size.width)
            height = Int(size.height)
            self.imageDownscale = imageDownscale
        }
    }

    struct Failure: Encodable, Sendable {
        // MARK: Properties

        let kind: String
        let details: String?

        // MARK: Lifecycle

        init(reason: TestFailureReason) {
            switch reason {
            case let .internal(message):
                kind = "internal"
                details = message
            case .snapshotMismatch:
                kind = "snapshotMismatch"
                details = nil
            case let .actionExecutionFailed(message):
                kind = "actionExecutionFailed"
                details = message
            case let .networkRequestStatusMismatch(expected, actual):
                kind = "networkRequestStatusMismatch"
                details = "expected status \(expected), actual status \(actual)"
            case let .networkRequestResponseMismatch(key, comparisonType, actual):
                kind = "networkRequestResponseMismatch"
                details = "key \(key), comparison \(comparisonType), actual \(actual ?? "none")"
            case let .scriptExecutionFailed(message):
                kind = "scriptExecutionFailed"
                details = message
            }
        }
    }

    struct ComplexStep: Encodable, Sendable {
        // MARK: Properties

        let type: String
        let note: String

        // MARK: Lifecycle

        init(type: String, note: String = "complex step, no details") {
            self.type = type
            self.note = note
        }
    }

    struct PreviousStepMatch: Encodable, Sendable {
        // MARK: Properties

        let actualMatchesPreviousStep: Float
        let threshold: Float

        // MARK: Lifecycle

        init(score: Float, threshold: Int) {
            actualMatchesPreviousStep = score
            self.threshold = Float(threshold) / 100.0
        }
    }

    struct TestGoal: Encodable, Sendable {
        // MARK: Properties

        let name: String
        let description: String?

        // MARK: Lifecycle

        init(testCase: TestCase) {
            name = testCase.name
            description = testCase.description
        }
    }

    struct TestPlanStep: Encodable, Sendable {
        // MARK: Properties

        let index: Int
        let type: String
        let description: String
        let isFailed: Bool

        // MARK: Lifecycle

        init(index: Int, step: StepGroupType, isFailed: Bool) {
            self.index = index
            self.isFailed = isFailed
            description = step.description

            switch step {
            case .default:
                type = "default"
            case .linkedSteps:
                type = "linkedSteps"
            case .networkRequest:
                type = "networkRequest"
            case .script:
                type = "script"
            }
        }
    }

    struct ViewElement: Encodable, Sendable {
        // MARK: Properties

        let type: String
        let name: String
        let description: String
        let identifier: String
        let x: Int
        let y: Int
        let width: Int
        let height: Int

        // MARK: Lifecycle

        init(element: UIElement) {
            type = element.type
            name = element.name
            description = element.elementDescription
            identifier = element.identifier
            x = Int(element.x)
            y = Int(element.y)
            width = Int(element.width)
            height = Int(element.height)
        }
    }
}
