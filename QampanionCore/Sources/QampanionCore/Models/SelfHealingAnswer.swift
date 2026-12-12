//
//  SelfHealingAnswer.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct SelfHealingAnswer: Decodable, Sendable {
    // MARK: Nested Types

    struct CurrentStep: Decodable, Sendable {
        let useActualSnapshot: Bool
        let actions: [ActionAnswer]?
    }

    struct PreviousStep: Decodable, Sendable {
        let actions: [ActionAnswer]?
    }

    struct ActionAnswer: Decodable, Sendable {
        // MARK: Nested Types

        enum Kind: String, Decodable, Sendable {
            case tap
            case swipe
            case type
            case wait
        }

        // MARK: Properties

        let type: Kind
        let x: Double?
        let y: Double?
        let toX: Double?
        let toY: Double?
        let text: String?
        let seconds: Int?
        let description: String
    }

    // MARK: Properties

    let verdict: SelfHealingVerdict
    let reason: String
    let currentStep: CurrentStep?
    let previousStep: PreviousStep?
}
