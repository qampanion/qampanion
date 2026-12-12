//
//  SelfHealingService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import CoreGraphics
import Foundation
import Logging
import Mockable

// MARK: - SelfHealingServicing

@Mockable
protocol SelfHealingServicing: Sendable {
    func decide(input: SelfHealingInput) async throws(SelfHealingServiceError) -> SelfHealingDecision
}

// MARK: - SelfHealingServiceError

enum SelfHealingServiceError: ServiceError, Sendable {
    case ai(AIServiceError)
    case updateWithoutChanges
    case changesNotAllowed
    case previousStepNotEditable
    case actualSnapshotUnavailable
    case missingActionFields
    case coordinatesOutOfScreen
    case invalidWaitDuration
    indirect case rejected(SelfHealingServiceError, usage: AIUsage?)

    // MARK: Computed Properties

    var errorMessage: String {
        switch self {
        case let .ai(error):
            error.errorMessage
        case .updateWithoutChanges:
            localized("SelfHealing.Error.UpdateWithoutChanges")
        case .changesNotAllowed:
            localized("SelfHealing.Error.ChangesNotAllowed")
        case .previousStepNotEditable:
            localized("SelfHealing.Error.PreviousStepNotEditable")
        case .actualSnapshotUnavailable:
            localized("SelfHealing.Error.ActualSnapshotUnavailable")
        case .missingActionFields:
            localized("SelfHealing.Error.MissingActionFields")
        case .coordinatesOutOfScreen:
            localized("SelfHealing.Error.CoordinatesOutOfScreen")
        case .invalidWaitDuration:
            localized("SelfHealing.Error.InvalidWaitDuration")
        case let .rejected(error, _):
            error.errorMessage
        }
    }

    var underlyingError: Error? {
        switch self {
        case let .ai(error):
            error
        case let .rejected(error, _):
            error.underlyingError
        default:
            nil
        }
    }

    var usage: AIUsage? {
        if case let .rejected(_, usage) = self {
            return usage
        }
        return nil
    }
}

// MARK: - SelfHealingService

struct SelfHealingService: SelfHealingServicing {
    // MARK: Properties

    private let aiService: AIServicing
    private let logger: Logger = Logger(SelfHealingService.self)
    private let prompt: SelfHealingPrompt

    // MARK: Lifecycle

    init(aiService: AIServicing) {
        self.aiService = aiService
        self.prompt = SelfHealingPrompt()
    }

    // MARK: Functions

    func decide(input: SelfHealingInput) async throws(SelfHealingServiceError) -> SelfHealingDecision {
        let completion: AICompletion<SelfHealingAnswer>

        do throws(AIServiceError) {
            completion = try await aiService.complete(
                connection: input.connection,
                system: makeSystemPrompt(projectPrompt: input.prompt),
                user: makeUserParts(for: input),
                schema: prompt.schema,
                as: SelfHealingAnswer.self,
            )
        } catch {
            throw .ai(error)
        }

        do throws(SelfHealingServiceError) {
            return try makeDecision(from: completion.answer, usage: completion.usage, input: input)
        } catch {
            logger.error(
                """
                Self-healing answer rejected: verdict: \(completion.answer.verdict.rawValue), \
                reason: \(completion.answer.reason), \
                useActualSnapshot: \(completion.answer.currentStep.map { String($0.useActualSnapshot) } ?? "null"), \
                current step actions: \(completion.answer.currentStep?.actions.map { String($0.count) } ?? "null"), \
                previous step actions: \(completion.answer.previousStep?.actions.map { String($0.count) } ?? "null"), \
                message: \(error.errorMessage)
                """
            )
            throw .rejected(error, usage: completion.usage)
        }
    }
}

// MARK: - Private Methods

private extension SelfHealingService {
    func makeDecision(from answer: SelfHealingAnswer, usage: AIUsage?, input: SelfHealingInput)
        throws(SelfHealingServiceError) -> SelfHealingDecision {
        if answer.previousStep?.actions?.isEmpty == false {
            guard case .default = input.previousStep else {
                throw .previousStepNotEditable
            }
        }

        let currentStepActions = try makeActions(from: answer.currentStep?.actions, screenSize: input.screenSize)
        let previousStepActions = try makeActions(from: answer.previousStep?.actions, screenSize: input.screenSize)
        let useActualSnapshot = answer.currentStep?.useActualSnapshot

        if useActualSnapshot == true, input.actualSnapshot == nil {
            throw .actualSnapshotUnavailable
        }

        let hasChanges = useActualSnapshot == true || currentStepActions != nil || previousStepActions != nil

        switch answer.verdict {
        case .update:
            guard hasChanges else {
                throw .updateWithoutChanges
            }
        case .skip, .terminated:
            guard !hasChanges else {
                throw .changesNotAllowed
            }
        }

        return SelfHealingDecision(
            verdict: answer.verdict,
            reason: answer.reason,
            useActualSnapshot: useActualSnapshot,
            currentStepActions: currentStepActions,
            previousStepActions: previousStepActions,
            usage: usage,
        )
    }

    func makeActions(
        from answers: [SelfHealingAnswer.ActionAnswer]?,
        screenSize: CGSize,
    ) throws(SelfHealingServiceError) -> [Action]? {
        guard let answers, !answers.isEmpty else {
            return nil
        }

        var actions: [Action] = []
        for answer in answers {
            actions.append(try makeAction(from: answer, screenSize: screenSize))
        }
        return actions
    }

    func makeAction(from answer: SelfHealingAnswer.ActionAnswer, screenSize: CGSize) throws(SelfHealingServiceError)
        -> Action {
        let type: ActionType

        switch answer.type {
        case .tap:
            guard let x = answer.x, let y = answer.y else {
                throw .missingActionFields
            }
            type = .tap(try makePoint(x: x, y: y, screenSize: screenSize))
        case .swipe:
            guard let x = answer.x, let y = answer.y, let toX = answer.toX, let toY = answer.toY else {
                throw .missingActionFields
            }
            type = .swipe(
                try makePoint(x: x, y: y, screenSize: screenSize),
                try makePoint(x: toX, y: toY, screenSize: screenSize),
            )
        case .type:
            guard let text = answer.text else {
                throw .missingActionFields
            }
            type = .type(text)
        case .wait:
            guard let seconds = answer.seconds else {
                throw .missingActionFields
            }
            guard seconds > 0 else {
                throw .invalidWaitDuration
            }
            type = .wait(seconds)
        }

        return Action(type: type, description: answer.description)
    }

    func makePoint(x: Double, y: Double, screenSize: CGSize) throws(SelfHealingServiceError) -> Point {
        let roundedX = x.rounded()
        let roundedY = y.rounded()

        guard roundedX >= 0, roundedX < screenSize.width, roundedY >= 0, roundedY < screenSize.height else {
            throw .coordinatesOutOfScreen
        }

        return Point(x: Int(roundedX), y: Int(roundedY))
    }

    func makeSystemPrompt(projectPrompt: String) -> String {
        let trimmedPrompt = projectPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPrompt.isEmpty else {
            return prompt.baseSystemPrompt
        }
        return prompt.baseSystemPrompt + "\n\nProject instructions:\n" + trimmedPrompt
    }

    func makeUserParts(for input: SelfHealingInput) -> [AIUserPart] {
        var parts: [AIUserPart] = [
            .text("Failure reason:"),
            .json(SelfHealingRequestPayload.Failure(reason: input.failureReason)),
            .text("Screen:"),
            .json(SelfHealingRequestPayload.Screen(size: input.screenSize, imageDownscale: input.scaleFactor)),
            .text("Current step (the failed step):"),
            .json(SelfHealingRequestPayload.StepPayload(step: input.failedStep)),
            .text("Previous step:"),
        ]

        switch input.previousStep {
        case let .default(step):
            parts.append(.json(SelfHealingRequestPayload.StepPayload(step: step)))
            if let snapshot = input.previousStepSnapshot {
                parts.append(.text("Expected snapshot of the previous step:"))
                parts.append(makeImagePart(snapshot.data))
            }
        case .linkedSteps:
            parts.append(.json(SelfHealingRequestPayload.ComplexStep(type: "linkedSteps")))
        case .networkRequest:
            parts.append(.json(SelfHealingRequestPayload.ComplexStep(type: "networkRequest")))
        case .script:
            parts.append(.json(SelfHealingRequestPayload.ComplexStep(type: "script")))
        case nil:
            parts.append(
                .json(SelfHealingRequestPayload.ComplexStep(type: "none", note: "the current step is the first step"))
            )
        }

        if let expected = input.expectedSnapshot {
            parts.append(.text("Expected snapshot of the current step:"))
            parts.append(makeImagePart(expected.data))
        }
        if let actual = input.actualSnapshot {
            parts.append(.text("Actual screen:"))
            parts.append(makeImagePart(actual.data))
        }
        if let diff = input.diffImage {
            parts.append(.text("Diff of expected and actual (changed pixels are marked):"))
            parts.append(makeImagePart(diff))
        }

        if let score = input.previousStepMatch, case let .default(step)? = input.previousStep {
            parts.append(
                .text(
                    """
                    Hint: how much the actual screen matches the expected snapshot of the previous step (0...1). Not a \
                    verdict:
                    """
                )
            )
            parts.append(
                .json(
                    SelfHealingRequestPayload.PreviousStepMatch(
                        score: score, threshold: step.parameters.snapshotCompareThreshold,
                    )
                )
            )
        }

        if let previousStepViewTree = input.previousStepViewTree {
            parts.append(
                .text(
                    """
                    View tree of the screen where the previous step started (its snapshot matched, before its \
                    actions):
                    """
                )
            )
            parts.append(.json(previousStepViewTree.map(SelfHealingRequestPayload.ViewElement.init)))
        }

        parts.append(.text("Test goal:"))
        parts.append(.json(SelfHealingRequestPayload.TestGoal(testCase: input.testCase)))
        parts.append(.text("Test plan (top-level steps, index starts at 0):"))
        parts.append(
            .json(
                input.testCase.steps.enumerated().map { index, step in
                    SelfHealingRequestPayload.TestPlanStep(
                        index: index, step: step, isFailed: index == input.failedStepIndex,
                    )
                }
            )
        )
        parts.append(.text("View tree of the actual screen (where the current step failed):"))
        parts.append(.json(input.viewTree.map(SelfHealingRequestPayload.ViewElement.init)))
        parts.append(.text("Past attempts on this step:"))
        parts.append(.json(input.pastAttempts))

        return parts
    }

    func makeImagePart(_ data: Data) -> AIUserPart {
        let isPNG = data.starts(with: [0x89, 0x50, 0x4E, 0x47])
        return .image(data, mimeType: isPNG ? "image/png" : "image/jpeg")
    }
}
