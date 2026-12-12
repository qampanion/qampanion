//
//  AnalyticsService.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import Firebase
import FirebaseAnalytics
import Foundation
import Logging
import QampanionCore

protocol AnalyticsServicing: AnyObject, Sendable {
    var isAvailable: Bool { get }
    var isEnabled: Bool { get }

    func track(eventName: AnalyticsEventName)
    func track(eventName: AnalyticsEventName, additionals: [String: String])
    func setEnabled(_ isEnabled: Bool)
}

final class AnalyticsService: AnalyticsServicing, Sendable {
    // MARK: Properties

    let isAvailable: Bool

    private let logger: Logger = Logger(AnalyticsService.self)
    private let storage: StorageWrapper<Bool?>
    private let isEnabledByBuild: Bool

    // MARK: Computed Properties

    var isEnabled: Bool {
        guard isAvailable else {
            return false
        }

        return storage.wrappedValue ?? isEnabledByBuild
    }

    // MARK: Lifecycle

    init() {
        let hasConfig = Bundle.main.url(forResource: "GoogleService-Info", withExtension: "plist") != nil
        isAvailable = hasConfig
        storage = StorageWrapper(.local(UserDefaultsKey.isAnalyticsEnabled.rawValue))
        isEnabledByBuild = Bundle.main.object(forInfoDictionaryKey: "QampanionAnalyticsEnabled") as? String == "YES"

        guard hasConfig else {
            return
        }

        FirebaseApp.configure()
        Analytics.setAnalyticsCollectionEnabled(isEnabled)
    }

    // MARK: Functions

    func setEnabled(_ isEnabled: Bool) {
        storage.wrappedValue = isEnabled

        guard isAvailable else {
            return
        }

        Analytics.setAnalyticsCollectionEnabled(isEnabled)
    }

    func track(eventName: AnalyticsEventName) {
        track(eventName: eventName, additionals: [:])
    }

    func track(eventName: AnalyticsEventName, additionals: [String: String]) {
        guard isAvailable else {
            return
        }

        let parameters: [String: Any] = additionals.isEmpty ? [:] : additionals
        Analytics.logEvent(eventName.rawValue, parameters: parameters.isEmpty ? nil : parameters)

        let additionalsString = additionals.map { "\($0.key)=\($0.value)" }.joined(separator: ", ")
        logger.info("Analytics Event\nName: \(eventName.rawValue)\nParameters: \(additionalsString)")
    }
}
