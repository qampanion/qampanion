//
//  ProjectYAMLCoderTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import CoreGraphics
import Foundation
@testable import QampanionCore
import Testing

@Suite("ProjectYAMLCoder")
struct ProjectYAMLCoderTests {
    @Test("Should round-trip a full project when it has test cases, plans, every step type and parameters")
    func decodeReturnsEncodedProjectWhenProjectIsFull() throws {
        // given
        let sut = makeSUT()
        let project = try makeFullProject()

        // when
        let data = try sut.encode(project)
        let decoded = try sut.decode(Project.self, from: data)

        // then
        #expect(decoded == project)
    }

    @Test("Should write priority keys first and sort lists by creation date then id when encoding")
    func encodeWritesStableOrderWhenProjectHasSeveralItems() throws {
        // given
        let sut = makeSUT()
        let early = makeTestCase(id: Self.id(1), name: "Early", createdDate: Date(timeIntervalSince1970: 1_500_000_000))
        let tieLow = makeTestCase(
            id: Self.id(2),
            name: "Tie low",
            createdDate: Date(timeIntervalSince1970: 1_600_000_000),
        )
        let tieHigh = makeTestCase(
            id: Self.id(3),
            name: "Tie high",
            createdDate: Date(timeIntervalSince1970: 1_600_000_000),
        )
        let late = makeTestCase(id: Self.id(0), name: "Late", createdDate: Date(timeIntervalSince1970: 1_700_000_000))
        let project = makeProject(testCases: [late, tieHigh, early, tieLow])

        // when
        let text = try String(decoding: sut.encode(project), as: UTF8.self)

        // then
        let positions = try [early, tieLow, tieHigh, late].map { testCase in
            try #require(text.range(of: testCase.id.uuidString)?.lowerBound)
        }
        #expect(positions == positions.sorted())
        #expect(text.hasPrefix("id: \(project.id.uuidString)\nname: "))
    }

    @Test("Should keep a text value as a string when it looks like another YAML type", arguments: [
        "true", "123", "1.5", "null", "~", "2026-01-01", "", "first line\nsecond line",
    ])
    func decodeKeepsStringWhenValueLooksLikeAnotherType(name: String) throws {
        // given
        let sut = makeSUT()
        let project = makeProject(name: name)

        // when
        let decoded = try sut.decode(Project.self, from: sut.encode(project))

        // then
        #expect(decoded.name == name)
    }

    @Test("Should use default values when an old file has no newer keys")
    func decodeUsesDefaultsWhenOldFileHasNoNewKeys() throws {
        // given
        let sut = makeSUT()
        let testCaseID = UUID()
        let yaml = """
        id: \(UUID().uuidString)
        name: Old project
        parameters:
          environments: []
        testCases:
          - id: \(testCaseID.uuidString)
            name: Login
            steps: []
            parameters:
              snapshotsCompareTimeInterval: 1
            defaultValues:
              snapshotThreshold: 95
              excludedZones: []
        testPlans: []
        updatedDate: 2026-01-01T10:00:00.000Z
        """

        // when
        let project = try sut.decode(Project.self, from: Data(yaml.utf8))

        // then
        #expect(project.name == "Old project")
        #expect(project.parameters.isSelfHealingEnabled == false)
        #expect(project.parameters.aiModel.isEmpty)
        #expect(project.parameters.selfHealingMaxCallsPerStep == DefaultSelfHealingMaxCallsPerStep.defaultValue)
        #expect(project.testCases[testCaseID.uuidString]?.name == "Login")
    }

    @Test("Should read the file when it starts with a byte order mark")
    func decodeReadsFileWhenFileHasByteOrderMark() throws {
        // given
        let sut = makeSUT()
        let project = makeProject(name: "Bom project")
        let data = try Data([0xEF, 0xBB, 0xBF]) + sut.encode(project)

        // when
        let decoded = try sut.decode(Project.self, from: data)

        // then
        #expect(decoded == project)
    }

    @Test("Should key test cases by the uppercase id when the file has a lowercase id")
    func decodeKeysTestCaseByUppercaseIDWhenFileHasLowercaseID() throws {
        // given
        let sut = makeSUT()
        let testCaseID = UUID()
        let yaml = Self.makeYAML(testCasesBlock: """
        testCases:
          - id: \(testCaseID.uuidString.lowercased())
            name: Login
            steps: []
            parameters:
              snapshotsCompareTimeInterval: 1
            defaultValues:
              snapshotThreshold: 95
              excludedZones: []
        """)

        // when
        let project = try sut.decode(Project.self, from: Data(yaml.utf8))

        // then
        #expect(project.testCases[testCaseID.uuidString]?.name == "Login")
    }

    @Test("Should round-trip a tapElement action when it has id, text or both", arguments: [
        ("login", nil),
        (nil, "Login"),
        ("login", "Login"),
    ] as [(String?, String?)])
    func decodeReturnsEncodedTapElementAction(id: String?, text: String?) throws {
        // given
        let sut = makeSUT()
        let selector = try ElementSelector(id: id, text: text)
        let action = Action(type: .tapElement(selector), description: "Tap element")
        let step = TestFixtures.step(actions: [action])
        let project = makeProject(testCases: [makeTestCase(name: "Case", steps: [.default(step)])])

        // when
        let data = try sut.encode(project)
        let decoded = try sut.decode(Project.self, from: data)

        // then
        let decodedStep = try #require(decoded.testCases.values.first?.steps.first)
        #expect(decodedStep == .default(step))
    }

    @Test("Should round-trip a tapElement action when it has regex selectors")
    func decodeReturnsEncodedTapElementActionWithRegex() throws {
        // given
        let sut = makeSUT()
        let selector = try ElementSelector(id: "log.*", text: "Log.*")
        let action = Action(type: .tapElement(selector), description: "Tap element")
        let step = TestFixtures.step(actions: [action])
        let project = makeProject(testCases: [makeTestCase(name: "Case", steps: [.default(step)])])

        // when
        let data = try sut.encode(project)
        let decoded = try sut.decode(Project.self, from: data)

        // then
        let decodedStep = try #require(decoded.testCases.values.first?.steps.first)
        #expect(decodedStep == .default(step))
        #expect(String(decoding: data, as: UTF8.self).contains("elementID"))
    }

    @Test("Should decode a tapElement action when the regex is invalid")
    func decodeReturnsActionWhenTapElementRegexIsInvalid() throws {
        // given
        let json = #"{"id":"\#(UUID().uuidString)","description":"Tap","type":"tapElement","elementText":"("}"#

        // when
        let action = try JSONDecoder().decode(Action.self, from: Data(json.utf8))

        // then
        #expect(action.type == .tapElement(try ElementSelector(text: "(")))
    }

    @Test("Should fail to decode a tapElement action when the selector has nested quantifiers")
    func decodeThrowsWhenTapElementSelectorIsUnsafe() {
        // given
        let json = #"{"id":"\#(UUID().uuidString)","description":"Tap","type":"tapElement","elementID":"(a+)+"}"#

        // when
        #expect {
            try JSONDecoder().decode(Action.self, from: Data(json.utf8))
        } throws: { error in
            guard case let DecodingError.dataCorrupted(context) = error else { return false }
            return context.codingPath.last?.stringValue == "elementID"
        }
    }

    @Test("Should fail to decode a tapElement action when it has neither id nor text", arguments: [
        [:],
        ["elementID": ""],
        ["elementText": ""],
    ] as [[String: String]])
    func decodeThrowsWhenTapElementHasNoSelector(selectorFields: [String: String]) throws {
        // given
        let fields = selectorFields.merging([
            "id": UUID().uuidString,
            "description": "Tap",
            "type": "tapElement",
        ]) { selector, _ in selector }
        let data = try JSONEncoder().encode(fields)

        // when
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(Action.self, from: data)
        }
    }

    @Test("Should decode a tapElement action with a nil id when elementID is empty and elementText is set")
    func decodeReturnsNilIDWhenElementIDIsEmpty() throws {
        // given
        let json = #"{"id":"\#(UUID().uuidString)","description":"Tap","type":"tapElement","elementID":"","elementText":"Login"}"#

        // when
        let action = try JSONDecoder().decode(Action.self, from: Data(json.utf8))

        // then
        #expect(action.type == .tapElement(try ElementSelector(text: "Login")))
    }

    @Test("Should round-trip the long press and assert actions", arguments: [
        "longPress", "longPressElement", "assertVisible", "assertNotVisible",
    ])
    func decodeReturnsEncodedMaestroActions(kind: String) throws {
        // given
        let sut = makeSUT()
        let selector = try ElementSelector(id: "login", text: "Login")
        let duration = try ActionDuration(seconds: 0.5)
        let type: ActionType = switch kind {
        case "longPress": .longPress(Point(x: 10, y: 20), duration)
        case "longPressElement": .longPressElement(selector, duration)
        case "assertVisible": .assertVisible(selector)
        default: .assertNotVisible(selector)
        }
        let step = TestFixtures.step(actions: [Action(type: type, description: kind)])
        let project = makeProject(testCases: [makeTestCase(name: "Case", steps: [.default(step)])])

        // when
        let data = try sut.encode(project)
        let decoded = try sut.decode(Project.self, from: data)

        // then
        let decodedStep = try #require(decoded.testCases.values.first?.steps.first)
        #expect(decodedStep == .default(step))
        #expect(String(decoding: data, as: UTF8.self).contains("type: \(kind)"))
    }

    @Test("Should decode a long press with a duration of 0")
    func decodeReturnsLongPressWithZeroSeconds() throws {
        // given
        let json = #"{"id":"\#(UUID().uuidString)","description":"Hold","type":"longPress","#
            + #""point":{"x":1,"y":2},"seconds":0}"#

        // when
        let action = try JSONDecoder().decode(Action.self, from: Data(json.utf8))

        // then
        #expect(action.type == .longPress(Point(x: 1, y: 2), try ActionDuration(seconds: 0)))
    }

    @Test("Should fail to decode a long press when the duration is negative or missing", arguments: [
        #""seconds":-1"#,
        #""other":1"#,
    ])
    func decodeThrowsWhenLongActionDurationIsInvalid(durationField: String) {
        // given
        let json = #"{"id":"\#(UUID().uuidString)","description":"Hold","type":"longPressElement","#
            + #""elementID":"a",\#(durationField)}"#

        // when
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(Action.self, from: Data(json.utf8))
        }
    }

    @Test("Should decode a long press with a duration of 10 seconds", arguments: ["longPress", "longPressElement"])
    func decodeReturnsLongPressWithMaximumSeconds(kind: String) throws {
        // given
        let target = kind == "longPress" ? #""point":{"x":1,"y":2}"# : #""elementID":"a""#
        let json = #"{"id":"\#(UUID().uuidString)","description":"Hold","type":"\#(kind)",\#(target),"seconds":10}"#

        // when
        let action = try JSONDecoder().decode(Action.self, from: Data(json.utf8))

        // then
        let duration = try ActionDuration(seconds: 10, maximum: ActionDuration.maximumLongPressSeconds)
        let expected: ActionType = kind == "longPress"
            ? .longPress(Point(x: 1, y: 2), duration)
            : .longPressElement(try ElementSelector(id: "a", text: nil), duration)
        #expect(action.type == expected)
    }

    @Test(
        "Should fail to decode a long press when the duration is above 10 seconds",
        arguments: ["longPress", "longPressElement"],
    )
    func decodeThrowsWhenLongPressSecondsAreAboveMaximum(kind: String) {
        // given
        let target = kind == "longPress" ? #""point":{"x":1,"y":2}"# : #""elementID":"a""#
        let json = #"{"id":"\#(UUID().uuidString)","description":"Hold","type":"\#(kind)",\#(target),"seconds":10.5}"#

        // when
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(Action.self, from: Data(json.utf8))
        }
    }

    @Test("Should decode a wait with seconds above the long press maximum", arguments: [15, 2_147_483])
    func decodeReturnsWaitSecondsAboveLongPressMaximum(seconds: Int) throws {
        // given
        let json = #"{"id":"\#(UUID().uuidString)","description":"Wait","type":"wait","seconds":\#(seconds)}"#

        // when
        let action = try JSONDecoder().decode(Action.self, from: Data(json.utf8))

        // then
        #expect(action.type == .wait(try ActionDuration(seconds: Double(seconds))))
    }

    @Test("Should decode a wait with whole and fractional seconds", arguments: [2, 0.5])
    func decodeReturnsWaitSeconds(seconds: Double) throws {
        // given
        let json = #"{"id":"\#(UUID().uuidString)","description":"Wait","type":"wait","seconds":\#(seconds)}"#

        // when
        let action = try JSONDecoder().decode(Action.self, from: Data(json.utf8))

        // then
        #expect(action.type == .wait(try ActionDuration(seconds: seconds)))
    }

    @Test("Should fail to decode a wait when the seconds are negative, not a number or missing", arguments: [
        #""seconds":-1"#,
        #""seconds":"NaN""#,
        #""other":1"#,
    ])
    func decodeThrowsWhenWaitSecondsAreInvalid(secondsField: String) {
        // given
        let json = #"{"id":"\#(UUID().uuidString)","description":"Wait","type":"wait",\#(secondsField)}"#

        // when
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(Action.self, from: Data(json.utf8))
        }
    }

    @Test("Should read old and new wait seconds from the file and write whole seconds without a fraction")
    func yamlKeepsWholeWaitSeconds() throws {
        // given
        let sut = makeSUT()
        let actions = [
            Action(type: .wait(try ActionDuration(seconds: 2)), description: "Whole"),
            Action(type: .wait(try ActionDuration(seconds: 0.5)), description: "Fraction"),
        ]
        let step = TestFixtures.step(actions: actions)
        let project = makeProject(testCases: [makeTestCase(name: "Case", steps: [.default(step)])])

        // when
        let text = String(decoding: try sut.encode(project), as: UTF8.self)
        let decoded = try sut.decode(Project.self, from: Data(text.utf8))

        // then
        #expect(text.contains("seconds: 2\n"))
        #expect(text.contains("seconds: 0.5\n"))
        #expect(decoded.testCases.values.first?.steps == [.default(step)])
    }

    @Test("Should fail to decode an assert action when it has no selector", arguments: [
        "assertVisible", "assertNotVisible",
    ])
    func decodeThrowsWhenAssertHasNoSelector(kind: String) {
        // given
        let json = #"{"id":"\#(UUID().uuidString)","description":"Check","type":"\#(kind)"}"#

        // when
        #expect(throws: DecodingError.self) {
            try JSONDecoder().decode(Action.self, from: Data(json.utf8))
        }
    }

    @Test("Should throw invalidFile with the position when the YAML is malformed")
    func decodeThrowsInvalidFileWithPositionWhenYAMLIsMalformed() {
        // given
        let sut = makeSUT()
        let data = Data("id: [unclosed\nname: Broken".utf8)

        // when
        #expect {
            try sut.decode(Project.self, from: data)
        } throws: { error in
            guard case let .invalidFile(message) = error as? ProjectFileError else {
                return false
            }
            return message.hasPrefix("project.yaml, line ") && message.contains("column")
        }
    }

    @Test("Should throw invalidFile with the key path when the file does not match the project format", arguments: [
        InvalidFileCase(
            name: "missing key",
            yaml: makeYAML(name: nil),
            expectedMessagePart: "missing key \"name\"",
        ),
        InvalidFileCase(
            name: "wrong type",
            yaml: makeYAML(parameters: "5"),
            expectedMessagePart: "project.yaml, parameters: expected",
        ),
    ])
    func decodeThrowsInvalidFileWithKeyPathWhenFileDoesNotMatchFormat(invalidFile: InvalidFileCase) {
        // given
        let sut = makeSUT()

        // when
        #expect {
            try sut.decode(Project.self, from: Data(invalidFile.yaml.utf8))
        } throws: { error in
            guard case let .invalidFile(message) = error as? ProjectFileError else {
                return false
            }
            return message.contains(invalidFile.expectedMessagePart)
        }
    }

    @Test("Should throw invalidFile when the file is empty or its list items are not valid", arguments: [
        InvalidFileCase(name: "empty file", yaml: "", expectedMessagePart: "project.yaml is empty"),
        InvalidFileCase(
            name: "item without id",
            yaml: makeYAML(testCasesBlock: "testCases:\n  - name: Login"),
            expectedMessagePart: "string 'id'",
        ),
        InvalidFileCase(
            name: "duplicate id",
            yaml: makeYAML(testCasesBlock: """
            testCases:
              - id: \(duplicateID)
                name: One
              - id: \(duplicateID.lowercased())
                name: Two
            """),
            expectedMessagePart: "more than one item with the same id",
        ),
    ])
    func decodeThrowsInvalidFileWhenFileIsEmptyOrListItemsAreNotValid(invalidFile: InvalidFileCase) {
        // given
        let sut = makeSUT()

        // when
        #expect {
            try sut.decode(Project.self, from: Data(invalidFile.yaml.utf8))
        } throws: { error in
            guard case let .invalidFile(message) = error as? ProjectFileError else {
                return false
            }
            return message.contains(invalidFile.expectedMessagePart)
        }
    }
}

// MARK: - Helpers

private let duplicateID = "7E4C3B50-0F0B-4A57-9B0A-6A5B1C0D2E11"

extension ProjectYAMLCoderTests {
    struct InvalidFileCase: Sendable, CustomTestStringConvertible {
        // MARK: Properties

        let name: String
        let yaml: String
        let expectedMessagePart: String

        // MARK: Computed Properties

        var testDescription: String { name }
    }
}

private extension ProjectYAMLCoderTests {
    func makeSUT() -> ProjectYAMLCoder {
        ProjectYAMLCoder()
    }

    static func makeYAML(
        name: String? = "Project",
        parameters: String = "{environments: []}",
        testCasesBlock: String = "testCases: []",
    ) -> String {
        var lines = ["id: \(UUID().uuidString)"]
        if let name {
            lines.append("name: \(name)")
        }
        lines.append("parameters: \(parameters)")
        lines.append(testCasesBlock)
        lines.append("testPlans: []")
        lines.append("updatedDate: 2026-01-01T10:00:00.000Z")
        return lines.joined(separator: "\n")
    }

    func makeProject(
        name: String = "Project",
        testCases: [TestCase] = [],
        testPlans: [TestPlan] = [],
        parameters: ProjectParameters = ProjectParameters(environments: []),
    ) -> Project {
        Project(
            name: name,
            description: nil,
            parameters: parameters,
            testCases: Dictionary(uniqueKeysWithValues: testCases.map { ($0.id.uuidString, $0) }),
            testPlans: Dictionary(uniqueKeysWithValues: testPlans.map { ($0.id.uuidString, $0) }),
            updatedDate: Date(timeIntervalSince1970: 1_700_000_000),
        )
    }

    static func id(_ number: Int) -> UUID {
        UUID(uuidString: "00000000-0000-0000-0000-00000000000\(number)") ?? UUID()
    }

    func makeTestCase(
        id: UUID = UUID(),
        name: String,
        createdDate: Date = Date(timeIntervalSince1970: 1_700_000_000),
        steps: [StepGroupType] = [],
        deviceParameters: TestCaseDeviceParameters? = nil,
    ) -> TestCase {
        TestCase(
            id: id,
            createdDate: createdDate,
            updatedDate: createdDate,
            name: name,
            description: "Description of \(name)",
            steps: steps,
            parameters: TestCaseParameters(),
            defaultValues: TestCaseDefaultValues(excludedZones: [makeExcludedZone(type: .global)]),
            deviceParameters: deviceParameters,
        )
    }

    func makeExcludedZone(type: ExcludedZoneType) -> ExcludedZone {
        ExcludedZone(
            description: "Clock",
            position: CGPoint(x: 10, y: 20),
            size: CGSize(width: 100, height: 40),
            isEnabled: true,
            type: type,
        )
    }

    func makeFullProject() throws -> Project {
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        let defaultStep = Step(
            description: "Log in",
            actions: [
                Action(type: .tap(Point(x: 1, y: 2)), description: "Tap login"),
                Action(type: .swipe(Point(x: 1, y: 2), Point(x: 3, y: 4)), description: "Swipe up"),
                Action(type: .type("user: name\nsecond line"), description: "Type name"),
                Action(type: .wait(try ActionDuration(seconds: 3)), description: "Wait"),
            ],
            excludedZones: [makeExcludedZone(type: .local)],
            snapshot: SnapshotMetadata(size: CGSize(width: 390, height: 844), operatingSystem: .ios, createdDate: date),
            parameters: StepParameters(snapshotCompareThreshold: 90, isRequiredStep: false),
        )
        let networkStep = NetworkRequestStep(
            description: "Call API",
            url: "https://example.com/api",
            method: .post,
            headers: "{\"Accept\": \"application/json\"}",
            body: "{\"key\": \"value\"}",
            expectedStatusCode: 201,
            expectedResponseParameters: [
                ResponseComparisonParameter(
                    description: "Token",
                    key: "token",
                    comparisonType: .equal("abc"),
                    environmentKey: "TOKEN",
                )
            ],
        )
        let linkedCase = makeTestCase(name: "Linked")
        let testCase = makeTestCase(
            name: "Login",
            steps: [
                .default(defaultStep),
                .networkRequest(networkStep),
                .script(ScriptStep(description: "Seed", script: "echo one\necho two", isRequired: false)),
                .linkedSteps(LinkedStep(description: "Linked", testCaseID: linkedCase.id, isRequired: true)),
            ],
            deviceParameters: TestCaseDeviceParameters(
                operatingSystem: .android,
                screenSize: CGSize(width: 1080, height: 2400),
            ),
        )
        let testPlan = TestPlan(
            createdDate: date,
            updatedDate: date,
            name: "Smoke",
            description: nil,
            testCaseIDs: [testCase.id, linkedCase.id],
        )
        let parameters = ProjectParameters(
            environments: [ProjectEnvironment(id: UUID(), key: "TOKEN", value: "secret")],
            aiBaseURL: "https://ai.example.com",
            aiModel: "model",
            isSelfHealingEnabled: true,
            selfHealingPrompt: "Be careful",
            selfHealingMaxCallsPerTestCase: 7,
            selfHealingMaxCallsPerStep: 3,
        )
        return makeProject(
            name: "Full project",
            testCases: [testCase, linkedCase],
            testPlans: [testPlan],
            parameters: parameters,
        )
    }
}
