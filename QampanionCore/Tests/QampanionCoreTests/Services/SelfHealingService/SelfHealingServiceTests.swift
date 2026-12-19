//
//  SelfHealingServiceTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 18.12.2026.
//

import CoreGraphics
import Foundation
@testable import QampanionCore
import Testing

@Suite("SelfHealingService")
struct SelfHealingServiceTests {
    @Test(
        "Should decode every action kind of the answer",
        arguments: [
            "tap", "tapElement", "longPress", "longPressElement", "swipe", "type", "wait", "assertVisible",
            "assertNotVisible",
        ],
    )
    func decodesEveryKind(kind: String) throws {
        // given
        let json = Self.answerJSON(actions: [Self.actionJSON(type: kind)])

        // when
        let answer = try JSONDecoder().decode(SelfHealingAnswer.self, from: Data(json.utf8))

        // then
        #expect(answer.currentStep?.actions?.first?.type.rawValue == kind)
    }

    @Test("Should decode element fields and long press seconds")
    func decodesNewFields() throws {
        // given
        let json = Self.answerJSON(
            actions: [Self.actionJSON(type: "longPressElement", fields: #""elementID": "login", "seconds": 1.5"#)]
        )

        // when
        let answer = try JSONDecoder().decode(SelfHealingAnswer.self, from: Data(json.utf8))

        // then
        let action = try #require(answer.currentStep?.actions?.first)
        #expect(action.elementID == "login")
        #expect(action.seconds == 1.5)
        #expect(action.elementText == nil)
    }

    @Test("Should decode fractional wait seconds")
    func decodesFractionalWaitSeconds() throws {
        // given
        let json = Self.answerJSON(actions: [Self.actionJSON(type: "wait", fields: #""seconds": 0.5"#)])

        // when
        let answer = try JSONDecoder().decode(SelfHealingAnswer.self, from: Data(json.utf8))

        // then
        #expect(answer.currentStep?.actions?.first?.seconds == 0.5)
    }

    @Test("Should build an action for each new kind")
    func buildsActions() async throws {
        // given
        let selector = try ElementSelector(id: "login", text: "Sign in")
        let duration = try ActionDuration(seconds: 1.5)
        let selectorFields = #""elementID": "login", "elementText": "Sign in""#
        let actions = [
            Self.actionJSON(type: "tap", fields: #""x": 10, "y": 20"#),
            Self.actionJSON(type: "tapElement", fields: selectorFields),
            Self.actionJSON(type: "longPress", fields: #""x": 10, "y": 20, "seconds": 1.5"#),
            Self.actionJSON(type: "longPressElement", fields: selectorFields + #", "seconds": 1.5"#),
            Self.actionJSON(type: "assertVisible", fields: #""elementID": "a""#),
            Self.actionJSON(type: "assertNotVisible", fields: #""elementID": "b""#),
        ]

        let original = TestFixtures.step(actions: [
            Action(type: .tap(Point(x: 1, y: 2)), description: "Old"),
            Action(type: .tapElement(try ElementSelector(id: "old")), description: "Old"),
            Action(type: .longPress(Point(x: 1, y: 2), duration), description: "Old"),
            Action(type: .longPressElement(try ElementSelector(id: "old"), duration), description: "Old"),
            Action(type: .assertVisible(try ElementSelector(id: "a")), description: "Old"),
            Action(type: .assertNotVisible(try ElementSelector(id: "b")), description: "Old"),
        ])

        // when
        let decision = try await Self.decide(actions: actions, failedStep: original)

        // then
        #expect(
            decision.currentStepActions?.map(\.type) == [
                .tap(Point(x: 10, y: 20)),
                .tapElement(selector),
                .longPress(Point(x: 10, y: 20), duration),
                .longPressElement(selector, duration),
                .assertVisible(try ElementSelector(id: "a")),
                .assertNotVisible(try ElementSelector(id: "b")),
            ]
        )
    }

    @Test(
        "Should reject an action with missing fields",
        arguments: [
            ("tapElement", ""),
            ("tapElement", #""elementID": """#),
            ("longPress", #""x": 10, "y": 20"#),
            ("longPress", #""seconds": 1"#),
            ("longPressElement", #""elementID": "login""#),
            ("longPressElement", #""seconds": 1"#),
            ("assertVisible", ""),
            ("assertNotVisible", ""),
        ],
    )
    func rejectsMissingFields(kind: String, fields: String) async {
        // when
        await #expect {
            try await Self.decide(actions: [Self.actionJSON(type: kind, fields: fields)])
        } throws: { error in
            guard case let .rejected(inner, _) = error as? SelfHealingServiceError else { return false }
            switch inner {
            case .missingActionFields, .invalidActionFields:
                return true
            default:
                return false
            }
        }
    }

    @Test("Should accept a wait action with zero seconds")
    func acceptsZeroWait() async throws {
        // given
        let actions = [Self.actionJSON(type: "wait", fields: #""seconds": 0"#)]
        let original = TestFixtures.step(actions: [Action(
            type: .wait(try ActionDuration(seconds: 2)),
            description: "Old",
        )])

        // when
        let decision = try await Self.decide(actions: actions, failedStep: original)

        // then
        #expect(decision.currentStepActions?.map(\.type) == [.wait(try ActionDuration(seconds: 0))])
    }

    @Test(
        "Should reject a wait or long press action without seconds",
        arguments: [
            ("longPress", #""x": 10, "y": 20"#),
            ("longPressElement", #""elementID": "login""#),
            ("wait", ""),
        ],
    )
    func rejectsMissingSeconds(kind: String, fields: String) async {
        // when
        await #expect {
            try await Self.decide(actions: [Self.actionJSON(type: kind, fields: fields)])
        } throws: { error in
            guard case let .rejected(inner, _) = error as? SelfHealingServiceError,
                  case .missingActionFields = inner else { return false }
            return true
        }
    }

    @Test("Should reject a negative wait duration")
    func rejectsNegativeWait() async {
        // when
        await #expect {
            try await Self.decide(actions: [Self.actionJSON(type: "wait", fields: #""seconds": -1"#)])
        } throws: { error in
            guard case let .rejected(inner, _) = error as? SelfHealingServiceError,
                  case .invalidActionFields = inner else { return false }
            return true
        }
    }

    @Test("Should reject a negative, NaN or above 10 long press duration", arguments: ["-1", "\"NaN\"", "10.5"])
    func rejectsInvalidLongPressSeconds(value: String) async {
        // given
        let fields = #""elementText": "Login", "seconds": "# + value

        // when
        await #expect {
            try await Self.decide(actions: [Self.actionJSON(type: "longPressElement", fields: fields)])
        } throws: { error in
            guard case let .rejected(inner, _) = error as? SelfHealingServiceError,
                  case .invalidActionFields = inner else { return false }
            return true
        }
    }

    @Test("Should reject a long press point outside the screen")
    func rejectsLongPressOutsideScreen() async {
        // given
        let fields = #""x": 500, "y": 10, "seconds": 1"#

        // when
        await #expect {
            try await Self.decide(actions: [Self.actionJSON(type: "longPress", fields: fields)])
        } throws: { error in
            guard case let .rejected(inner, _) = error as? SelfHealingServiceError,
                  case .coordinatesOutOfScreen = inner else { return false }
            return true
        }
    }

    @Test(
        "Should reject an assertion with a changed selector",
        arguments: [
            // elementID of assertVisible
            [
                #"{"type": "assertVisible", "description": "A", "elementID": "new_id"}"#,
                #"{"type": "assertNotVisible", "description": "B", "elementID": "b"}"#,
            ],
            // elementID of assertNotVisible
            [
                #"{"type": "assertVisible", "description": "A", "elementID": "a"}"#,
                #"{"type": "assertNotVisible", "description": "B", "elementID": "new_id"}"#,
            ],
            // elementText of assertVisible
            [
                #"{"type": "assertVisible", "description": "A", "elementID": "a", "elementText": "Title"}"#,
                #"{"type": "assertNotVisible", "description": "B", "elementID": "b"}"#,
            ],
        ],
    )
    func rejectsChangedAssertionSelector(actions: [String]) async throws {
        // given
        let original = try Self.assertionStep()

        // when
        await #expect {
            try await Self.decide(actions: actions, failedStep: original)
        } throws: { error in
            guard case let .rejected(inner, _) = error as? SelfHealingServiceError,
                  case .assertionsChanged = inner else { return false }
            return true
        }
    }

    @Test("Should accept unchanged assertions with a changed description")
    func acceptsChangedAssertionDescription() async throws {
        // given
        let original = try Self.assertionStep()
        let answer = [
            #"{"type": "assertVisible", "description": "New A", "elementID": "a"}"#,
            #"{"type": "assertNotVisible", "description": "New B", "elementID": "b"}"#,
        ]

        // when
        let decision = try await Self.decide(actions: answer, failedStep: original)

        // then
        #expect(decision.currentStepActions?.map(\.description) == ["New A", "New B"])
    }

    @Test("Should reject added actions around unchanged assertions")
    func rejectsAddedActionsAroundAssertions() async throws {
        // given
        let original = try Self.assertionStep()
        let answer = [
            Self.actionJSON(type: "tap", fields: #""x": 5, "y": 5"#),
            #"{"type": "assertVisible", "description": "A", "elementID": "a"}"#,
            Self.actionJSON(type: "wait", fields: #""seconds": 1"#),
            #"{"type": "assertNotVisible", "description": "B", "elementID": "b"}"#,
            Self.actionJSON(type: "type", fields: #""text": "hi""#),
        ]

        // when
        await #expect {
            try await Self.decide(actions: answer, failedStep: original)
        } throws: { error in
            Self.isRejected(error, as: .actionsChanged)
        }
    }

    @Test("Should reject a fix that is not in place", arguments: RejectedFix.allCases, FixTarget.allCases)
    func rejectsFixNotInPlace(fix: RejectedFix, target: FixTarget) async throws {
        // given
        let original = TestFixtures.step(actions: try fix.original())

        // when
        await #expect {
            try await Self.decide(actions: fix.answer, in: target, original: original)
        } throws: { error in
            Self.isRejected(error, as: .actionsChanged)
        }
    }

    @Test("Should accept a fix in place", arguments: AcceptedFix.allCases, FixTarget.allCases)
    func acceptsFixInPlace(fix: AcceptedFix, target: FixTarget) async throws {
        // given
        let original = TestFixtures.step(actions: try fix.original())

        // when
        let decision = try await Self.decide(actions: fix.answer, in: target, original: original)

        // then
        let actions = target == .current ? decision.currentStepActions : decision.previousStepActions
        #expect(actions?.map(\.type) == (try fix.expected()))
    }

    @Test("Should accept a previous step fix when the current step does not change")
    func acceptsPreviousStepFix() async throws {
        // given
        let previous = TestFixtures.step(actions: [Action(type: .tap(Point(x: 1, y: 1)), description: "Old")])
        let json = """
        {"verdict": "update", "reason": "Fix", "currentStep": null,
         "previousStep": {"actions": [\(Self.actionJSON(type: "tap", fields: #""x": 5, "y": 5"#))]}}
        """
        let service = SelfHealingService(aiService: StubAIService(json: json))

        // when
        let decision = try await service.decide(input: Self.makeInput(previousStep: .default(previous)))

        // then
        #expect(decision.currentStepActions == nil)
        #expect(decision.previousStepActions?.map(\.type) == [.tap(Point(x: 5, y: 5))])
    }

    @Test("Should reject the verdict skip when the failed step has an assertion")
    func rejectsSkipWithAssertion() async throws {
        // given
        let service = SelfHealingService(aiService: StubAIService(json: Self.verdictJSON("skip")))
        let input = Self.makeInput(failedStep: try Self.assertionStep())

        // when
        await #expect {
            try await service.decide(input: input)
        } throws: { error in
            Self.isRejected(error, as: .skipNotAllowed)
        }
    }

    @Test("Should accept the verdict skip when the failed step has no assertion")
    func acceptsSkipWithoutAssertion() async throws {
        // given
        let service = SelfHealingService(aiService: StubAIService(json: Self.verdictJSON("skip")))
        let step = TestFixtures.step(actions: [Action(type: .tap(Point(x: 1, y: 1)), description: "Tap")])

        // when
        let decision = try await service.decide(input: Self.makeInput(failedStep: step))

        // then
        #expect(decision.verdict == .skip)
    }

    @Test("Should reject useActualSnapshot when the failure is not a snapshot mismatch")
    func rejectsActualSnapshotOnActionFailure() async throws {
        // given
        let service = SelfHealingService(aiService: StubAIService(json: Self.snapshotJSON))
        let input = Self.makeInput(actualSnapshot: TestFixtures.snapshot())

        // when
        await #expect {
            try await service.decide(input: input)
        } throws: { error in
            Self.isRejected(error, as: .actualSnapshotNotAllowed)
        }
    }

    @Test("Should accept useActualSnapshot when the failure is a snapshot mismatch")
    func acceptsActualSnapshotOnSnapshotMismatch() async throws {
        // given
        let service = SelfHealingService(aiService: StubAIService(json: Self.snapshotJSON))
        let input = Self.makeInput(
            failureReason: .snapshotMismatch(try Self.mismatchInfo()),
            actualSnapshot: TestFixtures.snapshot(),
        )

        // when
        let decision = try await service.decide(input: input)

        // then
        #expect(decision.useActualSnapshot == true)
    }

    @Test(
        "Should reject an answer that drops, adds or reorders assertions",
        arguments: [
            // dropped
            [#"{"type": "assertVisible", "description": "A", "elementID": "a"}"#],
            // added
            [
                #"{"type": "assertVisible", "description": "A", "elementID": "a"}"#,
                #"{"type": "assertNotVisible", "description": "B", "elementID": "b"}"#,
                #"{"type": "assertVisible", "description": "C", "elementID": "c"}"#,
            ],
            // reordered
            [
                #"{"type": "assertNotVisible", "description": "B", "elementID": "b"}"#,
                #"{"type": "assertVisible", "description": "A", "elementID": "a"}"#,
            ],
            // changed kind
            [
                #"{"type": "tapElement", "description": "A", "elementID": "a"}"#,
                #"{"type": "assertNotVisible", "description": "B", "elementID": "b"}"#,
            ],
        ],
    )
    func rejectsChangedAssertions(actions: [String]) async throws {
        // given
        let original = try Self.assertionStep()

        // when
        await #expect {
            try await Self.decide(actions: actions, failedStep: original)
        } throws: { error in
            guard case let .rejected(inner, _) = error as? SelfHealingServiceError,
                  case .assertionsChanged = inner else { return false }
            return true
        }
    }

    @Test("Should reject changed assertions of the previous step")
    func rejectsChangedAssertionsOfPreviousStep() async throws {
        // given
        let previous = try Self.assertionStep()
        let json = """
        {"verdict": "update", "reason": "Fix", "currentStep": null,
         "previousStep": {"actions": [\(Self.actionJSON(type: "tap", fields: #""x": 5, "y": 5"#))]}}
        """
        let service = SelfHealingService(aiService: StubAIService(json: json))
        let input = Self.makeInput(previousStep: .default(previous))

        // when
        await #expect {
            try await service.decide(input: input)
        } throws: { error in
            guard case let .rejected(inner, _) = error as? SelfHealingServiceError,
                  case .assertionsChanged = inner else { return false }
            return true
        }
    }

    @Test("Should list the 9 action kinds in the schema in the required order")
    func schemaListsKinds() throws {
        // given
        let item = try Self.actionItemSchema()
        let properties = try #require(item["properties"] as? [String: Any])
        let type = try #require(properties["type"] as? [String: Any])

        // then
        #expect(type["enum"] as? [String] == [
            "tap", "tapElement", "longPress", "longPressElement", "swipe", "type", "wait", "assertVisible",
            "assertNotVisible",
        ])
    }

    @Test("Should require every property of the action object in the schema")
    func schemaRequiresAllProperties() throws {
        // given
        let item = try Self.actionItemSchema()
        let properties = try #require(item["properties"] as? [String: Any])

        // then
        #expect(Set(try #require(item["required"] as? [String])) == Set(properties.keys))
        #expect(item["additionalProperties"] as? Bool == false)
    }

    @Test("Should give seconds a nullable number type and not list holdSeconds in the schema")
    func schemaSecondsIsNullableNumber() throws {
        // given
        let item = try Self.actionItemSchema()
        let properties = try #require(item["properties"] as? [String: Any])
        let seconds = try #require(properties["seconds"] as? [String: Any])

        // then
        #expect(Set(try #require(seconds["type"] as? [String])) == ["number", "null"])
        #expect(properties["holdSeconds"] == nil)
        #expect(try !#require(item["required"] as? [String]).contains("holdSeconds"))
    }

    @Test("Should not forbid the current step actions in the base prompt")
    func basePromptAllowsCurrentStepActions() throws {
        #expect(try !SelfHealingPrompt().baseSystemPrompt().contains("Do not return currentStepActions"))
    }

    @Test("Should encode the identifier of a view element")
    func viewElementEncodesIdentifier() throws {
        // given
        let element = UIElement(
            x: 1, y: 2, width: 10, height: 20, type: "button", name: "Login", elementDescription: "",
            identifier: "login_button",
        )

        // when
        let data = try JSONEncoder().encode(SelfHealingRequestPayload.ViewElement(element: element))
        let object = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])

        // then
        #expect(object["identifier"] as? String == "login_button")
    }
}

// MARK: - Helpers

private extension SelfHealingServiceTests {
    static func actionItemSchema() throws -> [String: Any] {
        let data = try JSONEncoder().encode(SelfHealingPrompt().schema.schema)
        let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        let rootProperties = try #require(root["properties"] as? [String: Any])
        let currentStep = try #require(rootProperties["currentStep"] as? [String: Any])
        let stepProperties = try #require(currentStep["properties"] as? [String: Any])
        let actions = try #require(stepProperties["actions"] as? [String: Any])
        return try #require(actions["items"] as? [String: Any])
    }

    static func actionJSON(type: String, fields: String = "") -> String {
        let extra = fields.isEmpty ? "" : ", " + fields
        return #"{"type": "\#(type)", "description": "Action"\#(extra)}"#
    }

    static func answerJSON(actions: [String]) -> String {
        """
        {"verdict": "update", "reason": "Fix", "previousStep": null,
         "currentStep": {"useActualSnapshot": false, "actions": [\(actions.joined(separator: ","))]}}
        """
    }

    static func decide(actions: [String], failedStep: Step? = nil) async throws -> SelfHealingDecision {
        let service = SelfHealingService(aiService: StubAIService(json: answerJSON(actions: actions)))
        return try await service.decide(input: makeInput(failedStep: failedStep))
    }

    static let snapshotJSON = """
    {"verdict": "update", "reason": "Fix", "previousStep": null,
     "currentStep": {"useActualSnapshot": true, "actions": null}}
    """

    static func verdictJSON(_ verdict: String) -> String {
        """
        {"verdict": "\(verdict)", "reason": "Reason", "previousStep": null, "currentStep": null}
        """
    }

    static func isRejected(_ error: Error, as expected: SelfHealingServiceError) -> Bool {
        guard case let .rejected(inner, _) = error as? SelfHealingServiceError else { return false }
        return inner.errorMessage == expected.errorMessage
    }

    static func decide(actions: [String], in target: FixTarget, original: Step) async throws -> SelfHealingDecision {
        switch target {
        case .current:
            return try await decide(actions: actions, failedStep: original)
        case .previous:
            let json = """
            {"verdict": "update", "reason": "Fix", "currentStep": null,
             "previousStep": {"actions": [\(actions.joined(separator: ","))]}}
            """
            let service = SelfHealingService(aiService: StubAIService(json: json))
            return try await service.decide(input: makeInput(previousStep: .default(original)))
        }
    }

    static func mismatchInfo() throws -> SnapshotMismatchInfo {
        let context = try #require(
            CGContext(
                data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue,
            )
        )
        let image = try #require(context.makeImage())
        return SnapshotMismatchInfo(id: UUID(), original: nil, actual: nil, diff: image)
    }

    static func assertionStep() throws -> Step {
        let visible = Action(type: .assertVisible(try ElementSelector(id: "a")), description: "A")
        let notVisible = Action(type: .assertNotVisible(try ElementSelector(id: "b")), description: "B")
        return TestFixtures.step(actions: [visible, notVisible])
    }

    static func makeInput(
        failedStep: Step? = nil,
        previousStep: StepGroupType? = nil,
        failureReason: TestFailureReason = .actionExecutionFailed("Failed"),
        actualSnapshot: SnapshotData? = nil,
    ) -> SelfHealingInput {
        let step = failedStep ?? TestFixtures.step()
        return SelfHealingInput(
            testCase: TestFixtures.testCase(steps: [.default(step)]),
            failedStepIndex: 0,
            failedStep: step,
            failureReason: failureReason,
            previousStep: previousStep,
            previousStepMatch: nil,
            expectedSnapshot: nil,
            previousStepSnapshot: nil,
            actualSnapshot: actualSnapshot,
            diffImage: nil,
            screenSize: CGSize(width: 100, height: 200),
            scaleFactor: 1,
            viewTree: [],
            previousStepViewTree: nil,
            pastAttempts: [],
            prompt: "",
            connection: AIConnection(baseURL: "https://example.com", token: "token", model: "model"),
        )
    }
}

private struct StubAIService: AIServicing {
    // MARK: Properties

    let json: String

    // MARK: Functions

    func complete<Answer: Decodable & Sendable>(
        connection _: AIConnection,
        system _: String,
        user _: [AIUserPart],
        schema _: AIResponseSchema,
        as type: Answer.Type,
    ) async throws(AIServiceError) -> AICompletion<Answer> {
        let decoder = JSONDecoder()
        decoder.nonConformingFloatDecodingStrategy = .convertFromString(
            positiveInfinity: "Infinity", negativeInfinity: "-Infinity", nan: "NaN",
        )
        do {
            return AICompletion(answer: try decoder.decode(type, from: Data(json.utf8)), usage: nil)
        } catch {
            throw .missingSettings
        }
    }
}

// MARK: - Scenarios

enum FixTarget: CaseIterable, Sendable {
    case current
    case previous
}

enum RejectedFix: CaseIterable, Sendable {
    case reorderedAssertionAndTap
    case longPressElementToTapElement
    case changedLongPressSeconds
    case changedLongPressElementSeconds
    case changedTypeText
    case addedAction
    case removedAction

    // MARK: Computed Properties

    var answer: [String] {
        let tapElement = SelfHealingServiceTests.actionJSON(type: "tapElement", fields: #""elementID": "x""#)
        let assertNotVisible = SelfHealingServiceTests.actionJSON(
            type: "assertNotVisible", fields: #""elementID": "x""#,
        )
        switch self {
        case .reorderedAssertionAndTap:
            return [tapElement, assertNotVisible]
        case .longPressElementToTapElement:
            return [tapElement]
        case .changedLongPressSeconds:
            return [SelfHealingServiceTests.actionJSON(type: "longPress", fields: #""x": 1, "y": 2, "seconds": 3"#)]
        case .changedLongPressElementSeconds:
            return [
                SelfHealingServiceTests.actionJSON(
                    type: "longPressElement", fields: #""elementID": "x", "seconds": 3"#,
                )
            ]
        case .changedTypeText:
            return [SelfHealingServiceTests.actionJSON(type: "type", fields: #""text": "new""#)]
        case .addedAction:
            return [tapElement, SelfHealingServiceTests.actionJSON(type: "wait", fields: #""seconds": 1"#)]
        case .removedAction:
            return [tapElement]
        }
    }

    // MARK: Functions

    func original() throws -> [Action] {
        let selector = try ElementSelector(id: "x")
        let duration = try ActionDuration(seconds: 1.5)
        let types: [ActionType] = switch self {
        case .reorderedAssertionAndTap:
            [.assertNotVisible(selector), .tapElement(selector)]
        case .longPressElementToTapElement:
            [.longPressElement(selector, duration)]
        case .changedLongPressSeconds:
            [.longPress(Point(x: 1, y: 2), duration)]
        case .changedLongPressElementSeconds:
            [.longPressElement(selector, duration)]
        case .changedTypeText:
            [.type("old")]
        case .addedAction:
            [.tapElement(selector)]
        case .removedAction:
            [.tapElement(selector), .wait(duration)]
        }
        return types.map { Action(type: $0, description: "Old") }
    }
}

enum AcceptedFix: CaseIterable, Sendable {
    case tapElementSelector
    case tapPoint
    case waitSeconds
    case nextToUnchangedAssertion

    // MARK: Computed Properties

    var answer: [String] {
        switch self {
        case .tapElementSelector:
            [SelfHealingServiceTests.actionJSON(type: "tapElement", fields: #""elementID": "new""#)]
        case .tapPoint:
            [SelfHealingServiceTests.actionJSON(type: "tap", fields: #""x": 5, "y": 6"#)]
        case .waitSeconds:
            [SelfHealingServiceTests.actionJSON(type: "wait", fields: #""seconds": 4"#)]
        case .nextToUnchangedAssertion:
            [
                SelfHealingServiceTests.actionJSON(type: "assertVisible", fields: #""elementID": "a""#),
                SelfHealingServiceTests.actionJSON(type: "tapElement", fields: #""elementID": "b2""#),
            ]
        }
    }

    // MARK: Functions

    func original() throws -> [Action] {
        let types: [ActionType] = switch self {
        case .tapElementSelector:
            [.tapElement(try ElementSelector(id: "old"))]
        case .tapPoint:
            [.tap(Point(x: 1, y: 1))]
        case .waitSeconds:
            [.wait(try ActionDuration(seconds: 1))]
        case .nextToUnchangedAssertion:
            [.assertVisible(try ElementSelector(id: "a")), .tapElement(try ElementSelector(id: "b"))]
        }
        return types.map { Action(type: $0, description: "Old") }
    }

    func expected() throws -> [ActionType] {
        switch self {
        case .tapElementSelector:
            [.tapElement(try ElementSelector(id: "new"))]
        case .tapPoint:
            [.tap(Point(x: 5, y: 6))]
        case .waitSeconds:
            [.wait(try ActionDuration(seconds: 4))]
        case .nextToUnchangedAssertion:
            [.assertVisible(try ElementSelector(id: "a")), .tapElement(try ElementSelector(id: "b2"))]
        }
    }
}
