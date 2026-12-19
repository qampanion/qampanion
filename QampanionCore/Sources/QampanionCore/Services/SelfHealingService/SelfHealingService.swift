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
    case invalidActionFields
    case assertionsChanged
    case actionsChanged
    case skipNotAllowed
    case actualSnapshotNotAllowed
    case promptUnavailable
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
        case .invalidActionFields:
            localized("SelfHealing.Error.InvalidActionFields")
        case .assertionsChanged:
            localized("SelfHealing.Error.AssertionsChanged")
        case .actionsChanged:
            localized("SelfHealing.Error.ActionsChanged")
        case .skipNotAllowed:
            localized("SelfHealing.Error.SkipNotAllowed")
        case .actualSnapshotNotAllowed:
            localized("SelfHealing.Error.ActualSnapshotNotAllowed")
        case .promptUnavailable:
            localized("SelfHealing.Error.PromptUnavailable")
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
        let system = try makeSystemPrompt(projectPrompt: input.prompt)

        do throws(AIServiceError) {
            completion = try await aiService.complete(
                connection: input.connection,
                system: system,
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
        try validateInPlace(currentStepActions, original: input.failedStep.actions)
        if case let .default(step)? = input.previousStep {
            try validateInPlace(previousStepActions, original: step.actions)
        }

        let useActualSnapshot = answer.currentStep?.useActualSnapshot

        if useActualSnapshot == true, input.actualSnapshot == nil {
            throw .actualSnapshotUnavailable
        }

        if useActualSnapshot == true, !input.failureReason.isSnapshotMismatch {
            throw .actualSnapshotNotAllowed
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
            if answer.verdict == .skip, input.failedStep.actions.contains(where: { $0.type.isAssertion }) {
                throw .skipNotAllowed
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

    /// Checks that the new actions replace the original actions in place: same assertions, same count, same kind at
    /// each index, and the same fixed fields (assertion, long press seconds, type text).
    func validateInPlace(_ actions: [Action]?, original: [Action]) throws(SelfHealingServiceError) {
        guard let actions else {
            return
        }

        guard actions.map(\.type).filter(\.isAssertion) == original.map(\.type).filter(\.isAssertion) else {
            throw .assertionsChanged
        }

        guard actions.count == original.count else {
            throw .actionsChanged
        }

        for (new, old) in zip(actions, original) {
            guard new.type.kind == old.type.kind, new.type.keepsFixedFields(of: old.type) else {
                throw .actionsChanged
            }
        }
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
        case .tapElement:
            type = .tapElement(try makeSelector(from: answer))
        case .longPress:
            guard let x = answer.x, let y = answer.y else {
                throw .missingActionFields
            }
            type = .longPress(
                try makePoint(x: x, y: y, screenSize: screenSize),
                try makeDuration(from: answer, maximum: ActionDuration.maximumLongPressSeconds),
            )
        case .longPressElement:
            type = .longPressElement(
                try makeSelector(from: answer),
                try makeDuration(from: answer, maximum: ActionDuration.maximumLongPressSeconds),
            )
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
            type = .wait(try makeDuration(from: answer))
        case .assertVisible:
            type = .assertVisible(try makeSelector(from: answer))
        case .assertNotVisible:
            type = .assertNotVisible(try makeSelector(from: answer))
        }

        return Action(type: type, description: answer.description)
    }

    func makeSelector(from answer: SelfHealingAnswer.ActionAnswer) throws(SelfHealingServiceError) -> ElementSelector {
        do {
            return try ElementSelector(id: answer.elementID, text: answer.elementText)
        } catch {
            throw .invalidActionFields
        }
    }

    func makeDuration(
        from answer: SelfHealingAnswer.ActionAnswer,
        maximum: Double = ActionDuration.maximumSeconds,
    ) throws(SelfHealingServiceError) -> ActionDuration {
        guard let seconds = answer.seconds else {
            throw .missingActionFields
        }

        do {
            return try ActionDuration(seconds: seconds, maximum: maximum)
        } catch {
            throw .invalidActionFields
        }
    }

    func makePoint(x: Double, y: Double, screenSize: CGSize) throws(SelfHealingServiceError) -> Point {
        let roundedX = x.rounded()
        let roundedY = y.rounded()

        guard roundedX >= 0, roundedX < screenSize.width, roundedY >= 0, roundedY < screenSize.height else {
            throw .coordinatesOutOfScreen
        }

        return Point(x: Int(roundedX), y: Int(roundedY))
    }

    func makeSystemPrompt(projectPrompt: String) throws(SelfHealingServiceError) -> String {
        let basePrompt = try prompt.baseSystemPrompt()
        let trimmedPrompt = projectPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPrompt.isEmpty else {
            return basePrompt
        }
        return basePrompt + "\n\nProject instructions:\n" + trimmedPrompt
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

// MARK: - ActionType + SelfHealing

private extension TestFailureReason {
    var isSnapshotMismatch: Bool {
        if case .snapshotMismatch = self {
            return true
        }
        return false
    }
}

private extension ActionType {
    var isAssertion: Bool {
        switch kind {
        case .assertVisible, .assertNotVisible:
            true
        default:
            false
        }
    }

    /// Returns `true` when the fields that a fix must not change are equal. Both actions have the same kind.
    func keepsFixedFields(of original: ActionType) -> Bool {
        switch (self, original) {
        case let (.longPress(_, new), .longPress(_, old)), let (.longPressElement(_, new), .longPressElement(_, old)):
            new == old
        case let (.type(new), .type(old)):
            new == old
        case (.assertVisible, .assertVisible), (.assertNotVisible, .assertNotVisible):
            self == original
        default:
            true
        }
    }
}
