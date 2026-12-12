//
//  AnalyticsService.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import Foundation
import Logging
import QampanionCore

protocol AnalyticsServicing: AnyObject, Sendable {
    func track(eventName: AnalyticsEventName)
    func track(eventName: AnalyticsEventName, additionals: [String: String])
}

final class AnalyticsService: AnalyticsServicing, Sendable {
    // MARK: Properties

    private let logger: Logger = Logger(AnalyticsService.self)

    // MARK: Functions

    func track(eventName: AnalyticsEventName) {
        track(eventName: eventName, additionals: [:])
    }

    func track(eventName: AnalyticsEventName, additionals: [String: String]) {
        let additionalsString = additionals.map { "\($0.key)=\($0.value)" }.joined(separator: ", ")
        logger.info("Analytics Event\nName: \(eventName.rawValue)\nParameters: \(additionalsString)")
    }
}
