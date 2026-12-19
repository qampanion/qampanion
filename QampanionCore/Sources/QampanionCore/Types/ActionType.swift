//
//  ActionType.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Describes the type of an action.
public enum ActionType: Hashable, Sendable, CustomStringConvertible, CustomDebugStringConvertible {
    case tap(Point)
    case tapElement(ElementSelector)
    case longPress(Point, ActionDuration)
    case longPressElement(ElementSelector, ActionDuration)
    case swipe(Point, Point)
    case type(String)
    case wait(_ duration: ActionDuration)
    case assertVisible(ElementSelector)
    case assertNotVisible(ElementSelector)

    // MARK: Nested Types

    /// Describes the kind of an action.
    public enum Kind: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
        case tap
        case tapElement
        case longPress
        case longPressElement
        case swipe
        case type
        case wait
        case assertVisible
        case assertNotVisible

        // MARK: Computed Properties

        /// Returns the raw string value of the kind.
        public var id: String {
            rawValue
        }
    }

    // MARK: Computed Properties

    /// Returns the kind of the action.
    public var kind: Kind {
        switch self {
        case .tap:
            .tap
        case .tapElement:
            .tapElement
        case .longPress:
            .longPress
        case .longPressElement:
            .longPressElement
        case .swipe:
            .swipe
        case .type:
            .type
        case .wait:
            .wait
        case .assertVisible:
            .assertVisible
        case .assertNotVisible:
            .assertNotVisible
        }
    }

    public var isWaitingType: Bool {
        switch self {
        case .wait:
            return true
        default:
            return false
        }
    }

    public var description: String {
        switch self {
        case let .tap(point):
            localized("Common.ActionType.Tap_\(point.x.description)_\(point.y.description)")
        case let .tapElement(selector):
            localized("Common.ActionType.TapElement_\(selector.summary)")
        case let .longPress(point, duration):
            localized(
                """
                Common.ActionType.LongPress_\(point.x.description)_\(point.y.description)_\
                \(duration.seconds.shortDescription)
                """
            )
        case let .longPressElement(selector, duration):
            localized("Common.ActionType.LongPressElement_\(selector.summary)_\(duration.seconds.shortDescription)")
        case let .swipe(from, to):
            localized(
                "Common.ActionType.Swipe_from_\(from.x.description)_\(from.y.description)_to_\(to.x.description)_\(to.y.description)"
            )
        case let .type(text):
            localized("Common.ActionType.Type_\(text)")
        case let .wait(duration):
            localized("Common.ActionType.Wait_\(duration.seconds.shortDescription)")
        case let .assertVisible(selector):
            localized("Common.ActionType.AssertVisible_\(selector.summary)")
        case let .assertNotVisible(selector):
            localized("Common.ActionType.AssertNotVisible_\(selector.summary)")
        }
    }

    public var debugDescription: String {
        switch self {
        case let .tap(point):
            "Tap at \(point)"
        case let .tapElement(selector):
            "Tap element \(selector.summary)"
        case let .longPress(point, duration):
            "Long press at \(point) for \(duration.seconds) s"
        case let .longPressElement(selector, duration):
            "Long press element \(selector.summary) for \(duration.seconds) s"
        case let .swipe(from, to):
            "Swipe from \(from) to \(to)"
        case let .type(text):
            "Type '\(text)'"
        case let .wait(duration):
            "Wait \(duration.seconds) s"
        case let .assertVisible(selector):
            "Assert visible \(selector.summary)"
        case let .assertNotVisible(selector):
            "Assert not visible \(selector.summary)"
        }
    }
}
