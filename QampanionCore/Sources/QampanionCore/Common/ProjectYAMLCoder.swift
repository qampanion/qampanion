//
//  ProjectYAMLCoder.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Yams

enum ProjectFileError: ServiceError {
    case invalidFile(String)

    // MARK: Computed Properties

    var errorMessage: String {
        switch self {
        case let .invalidFile(message):
            message
        }
    }

    var underlyingError: Error? {
        nil
    }
}

/// Reads and writes the project file (`project.yaml`) through the shared JSON coders.
///
/// Field names and dates are the same as in JSON. Mapping keys follow a fixed priority order on every level.
/// Keys outside the priority list come after it, in alphabetical order.
/// The top-level `testCases` and `testPlans` are written as lists of objects
/// and read back as dictionaries keyed by `id`.
struct ProjectYAMLCoder {
    // MARK: Properties

    private let keyPriority: [String] = [
        "id", "name", "description", "type", "createdDate", "updatedDate",
        "parameters", "defaultValues", "deviceParameters", "testCaseIDs",
        "snapshot", "excludedZones", "actions", "steps", "testCases", "testPlans",
        "x", "y", "width", "height",
    ]

    private let topLevelListKeys: [String] = ["testCases", "testPlans"]

    private let fileName: String = "project.yaml"

    private let byteOrderMark: [UInt8] = [0xEF, 0xBB, 0xBF]

    // MARK: Functions

    func encode<T: Encodable>(_ value: T) throws -> Data {
        let json = try JSONEncoder.qampanion.encode(value)
        let object = try JSONSerialization.jsonObject(with: json, options: [.fragmentsAllowed])
        let yaml = try Yams.serialize(
            node: makeNode(from: makeTopLevelLists(from: object)),
            indent: 2,
            width: -1,
            allowUnicode: true,
            sortKeys: false,
        )
        return Data(yaml.utf8)
    }

    func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            return try decodeValue(type, from: data)
        } catch let error as YamlError {
            throw ProjectFileError.invalidFile(makeMessage(from: error))
        } catch let error as DecodingError {
            throw ProjectFileError.invalidFile(makeMessage(from: error))
        }
    }
}

// MARK: - Private Methods

private extension ProjectYAMLCoder {
    func decodeValue<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        let content = data.starts(with: byteOrderMark) ? data.dropFirst(byteOrderMark.count) : data

        guard let yaml = String(data: content, encoding: .utf8) else {
            throw DecodingError.dataCorrupted(
                DecodingError.Context(codingPath: [], debugDescription: "The file is not valid UTF-8.")
            )
        }

        guard let node = try Yams.compose(yaml: yaml, Resolver.default.removing(.timestamp)) else {
            throw ProjectFileError.invalidFile("\(fileName) is empty")
        }

        try validateKeys(of: node)
        let object = node.any

        let json = try JSONSerialization.data(
            withJSONObject: try makeJSONObject(from: try makeTopLevelMappings(from: object)),
            options: [.fragmentsAllowed],
        )
        return try JSONDecoder.qampanion.decode(type, from: json)
    }

    func validateKeys(of node: Node) throws {
        switch node {
        case let .mapping(mapping):
            for (key, value) in mapping {
                guard key.scalar != nil else {
                    let mark = key.mark
                    throw ProjectFileError.invalidFile(
                        "\(fileName), line \(mark?.line ?? 1), column \(mark?.column ?? 1): "
                            + "a mapping key must be a plain value"
                    )
                }

                try validateKeys(of: value)
            }
        case let .sequence(sequence):
            for item in sequence {
                try validateKeys(of: item)
            }
        case .scalar, .alias:
            break
        }
    }

    func makeMessage(from error: YamlError) -> String {
        switch error {
        case let .scanner(_, problem, mark, _), let .parser(_, problem, mark, _), let .composer(_, problem, mark, _):
            return "\(fileName), line \(mark.line), column \(mark.column): \(problem)"
        case let .reader(problem, offset?, _, yaml):
            let lines = yaml.prefix(offset).split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            return "\(fileName), line \(lines.count), column \((lines.last?.count ?? 0) + 1): \(problem)"
        case let .reader(problem, nil, _, _):
            return "\(fileName): \(problem)"
        case let .duplicatedKeysInMapping(_, context):
            return "\(fileName), line \(context.mark.line), column \(context.mark.column): duplicate keys in a mapping"
        case .no, .memory, .writer, .emitter, .representer, .dataCouldNotBeDecoded:
            return "\(fileName): \(error.description)"
        }
    }

    func makeMessage(from error: DecodingError) -> String {
        switch error {
        case let .keyNotFound(key, context):
            return makeMessage(path: context.codingPath, reason: "missing key \"\(key.stringValue)\"")
        case let .typeMismatch(type, context):
            return makeMessage(path: context.codingPath, reason: "expected \(makeTypeName(of: type))")
        case let .valueNotFound(_, context):
            return makeMessage(path: context.codingPath, reason: "missing value")
        case let .dataCorrupted(context):
            let reason = context.codingPath.isEmpty ? context.debugDescription : "invalid value"
            return makeMessage(path: context.codingPath, reason: reason)
        @unknown default:
            return makeMessage(path: [], reason: "the file is not valid in the project format")
        }
    }

    func makeMessage(path: [CodingKey], reason: String) -> String {
        var text = ""

        for (position, key) in path.enumerated() {
            if let index = key.intValue {
                text += "[\(index)]"
                continue
            }

            var name = key.stringValue

            if position == 1, topLevelListKeys.contains(path[0].stringValue), UUID(uuidString: name) == nil {
                name = "<invalid id>"
            }

            text += text.isEmpty ? name : ".\(name)"
        }

        return text.isEmpty ? "\(fileName): \(reason)" : "\(fileName), \(text): \(reason)"
    }

    func makeTypeName(of type: Any.Type) -> String {
        let name = String(describing: type)

        if name.hasPrefix("Dictionary") {
            return "a mapping"
        }

        if name.hasPrefix("Array") {
            return "a list"
        }

        return name
    }

    func isKeyOrderedBefore(_ lhs: String, _ rhs: String) -> Bool {
        switch (keyPriority.firstIndex(of: lhs), keyPriority.firstIndex(of: rhs)) {
        case let (lhsIndex?, rhsIndex?):
            return lhsIndex < rhsIndex
        case (.some, nil):
            return true
        case (nil, .some):
            return false
        case (nil, nil):
            return lhs < rhs
        }
    }

    func makeTopLevelLists(from value: Any) -> Any {
        guard var dictionary = value as? [String: Any] else {
            return value
        }

        for key in topLevelListKeys {
            guard let items = dictionary[key] as? [String: Any] else {
                continue
            }

            dictionary[key] = items.values
                .compactMap { $0 as? [String: Any] }
                .sorted { lhs, rhs in
                    let lhsDate = lhs["createdDate"] as? String ?? ""
                    let rhsDate = rhs["createdDate"] as? String ?? ""

                    if lhsDate != rhsDate {
                        return lhsDate < rhsDate
                    }

                    return (lhs["id"] as? String ?? "") < (rhs["id"] as? String ?? "")
                }
        }

        return dictionary
    }

    func makeTopLevelMappings(from value: Any?) throws -> Any? {
        guard var dictionary = value as? [AnyHashable: Any] else {
            return value
        }

        for key in topLevelListKeys {
            guard let items = dictionary[key] as? [Any] else {
                continue
            }

            var mapping: [AnyHashable: Any] = [:]

            for item in items {
                guard let object = item as? [AnyHashable: Any], let id = object["id"] as? String else {
                    throw DecodingError.dataCorrupted(
                        DecodingError.Context(
                            codingPath: [],
                            debugDescription: "Each item of '\(key)' must be a mapping with a string 'id'.",
                        )
                    )
                }

                let normalizedID = UUID(uuidString: id)?.uuidString ?? id

                guard mapping[normalizedID] == nil else {
                    throw DecodingError.dataCorrupted(
                        DecodingError.Context(
                            codingPath: [],
                            debugDescription: "The list '\(key)' has more than one item with the same id.",
                        )
                    )
                }

                mapping[normalizedID] = object
            }

            dictionary[key] = mapping
        }

        return dictionary
    }

    func makeNode(from value: Any) -> Node {
        switch value {
        case let dictionary as [String: Any]:
            let pairs = dictionary.keys.sorted(by: isKeyOrderedBefore).map { key in
                (makeStringNode(from: key), makeNode(from: dictionary[key] as Any))
            }
            return .mapping(Node.Mapping(pairs))
        case let array as [Any]:
            return .sequence(Node.Sequence(array.map { makeNode(from: $0) }))
        case let number as NSNumber:
            return makeNumberNode(from: number)
        case let string as String:
            return makeStringNode(from: string)
        default:
            return Node("null", Tag(.null))
        }
    }

    func makeNumberNode(from number: NSNumber) -> Node {
        if CFGetTypeID(number) == CFBooleanGetTypeID() {
            return Node(number.boolValue ? "true" : "false", Tag(.bool))
        }

        let type = String(cString: number.objCType)

        guard type == "d" || type == "f" else {
            return Node(number.stringValue, Tag(.int))
        }

        let double = number.doubleValue

        if double == double.rounded(), abs(double) < 1e15 {
            return Node(String(Int64(double)), Tag(.int))
        }

        var text = "\(double)"

        if !text.contains("."), let exponent = text.firstIndex(where: { $0 == "e" || $0 == "E" }) {
            text.insert(contentsOf: ".0", at: exponent)
        }

        return Node(text, Tag(.float))
    }

    func makeStringNode(from string: String) -> Node {
        if string.contains("\n") {
            return Node(string, Tag(.str), .literal)
        }

        let tag = Resolver.default.resolveTag(of: Node(string))

        if string.isEmpty || (tag != .str && tag != .timestamp) {
            return Node(string, Tag(.str), .singleQuoted)
        }

        return Node(string)
    }

    func makeJSONObject(from value: Any?) throws -> Any {
        switch value {
        case let dictionary as [AnyHashable: Any]:
            var result: [String: Any] = [:]

            for (key, item) in dictionary {
                let name = (key.base as? String) ?? String(describing: key.base)
                result[name] = try makeJSONObject(from: item)
            }

            return result
        case let array as [Any]:
            return try array.map { try makeJSONObject(from: $0) }
        case let number as Double where !number.isFinite:
            throw makeUnsupportedValueError()
        case is String, is Bool, is Int, is Double, is NSNull:
            return value as Any
        case .none:
            return NSNull()
        case .some:
            throw makeUnsupportedValueError()
        }
    }

    func makeUnsupportedValueError() -> DecodingError {
        DecodingError.dataCorrupted(
            DecodingError.Context(
                codingPath: [],
                debugDescription: "The file has a value that is not valid in the project format "
                    + "(for example .nan, .inf, or a tagged value).",
            )
        )
    }
}
