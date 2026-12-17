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
    case swipe(Point, Point)
    case type(String)
    case wait(_ seconds: Int)

    // MARK: Nested Types

    /// Describes the kind of an action.
    public enum Kind: String, CaseIterable, Codable, Hashable, Sendable, Identifiable {
        case tap
        case tapElement
        case swipe
        case type
        case wait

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
        case .swipe:
            .swipe
        case .type:
            .type
        case .wait:
            .wait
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
        case let .swipe(from, to):
            localized(
                "Common.ActionType.Swipe_from_\(from.x.description)_\(from.y.description)_to_\(to.x.description)_\(to.y.description)"
            )
        case let .type(text):
            localized("Common.ActionType.Type_\(text)")
        case let .wait(seconds):
            localized("Common.ActionType.Wait_\(seconds.description)")
        }
    }

    public var debugDescription: String {
        switch self {
        case let .tap(point):
            "Tap at \(point)"
        case let .tapElement(selector):
            "Tap element \(selector.summary)"
        case let .swipe(from, to):
            "Swipe from \(from) to \(to)"
        case let .type(text):
            "Type '\(text)'"
        case .wait(let seconds):
            "Wait '\(seconds)'"
        }
    }
}
