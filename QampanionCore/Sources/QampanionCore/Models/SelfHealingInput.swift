//
//  SelfHealingInput.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import CoreGraphics
import Foundation

struct SelfHealingInput: Sendable {
    /// Coordinates of all actions and of the view tree are pixels of the full device screen (`SnapshotData.size`).
    /// Images are smaller than the screen by `scaleFactor`.
    let testCase: TestCase
    let failedStepIndex: Int
    let failedStep: Step
    let failureReason: TestFailureReason
    let previousStep: StepGroupType?
    let previousStepMatch: Float?
    let expectedSnapshot: SnapshotData?
    let previousStepSnapshot: SnapshotData?
    let actualSnapshot: SnapshotData?
    let diffImage: Data?
    let screenSize: CGSize
    let scaleFactor: Int
    let viewTree: [UIElement]
    let previousStepViewTree: [UIElement]?
    let pastAttempts: [SelfHealingAttempt]
    let prompt: String
    let connection: AIConnection
}
