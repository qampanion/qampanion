//
//  URLRequest+Multipart.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import Foundation

/// Adds the ability to send multipart/form-data requests.
public extension URLRequest {
    /// Describes a file to send in a multipart request.
    struct File: Codable {
        // MARK: Properties

        let name: String
        let contentType: String
        let content: Data

        // MARK: Lifecycle

        public init(name: String, contentType: String, content: Data) {
            self.name = name
            self.contentType = contentType
            self.content = content
        }

        init(dictionary: [String: Any]) throws {
            self = try JSONDecoder().decode(File.self, from: JSONSerialization.data(withJSONObject: dictionary))
        }
    }

    /// Describes errors of building a multipart request.
    enum MultipartError: Error {
        case `internal`
        case decodeRequest
        case encodeFormField
    }

    /// Creates a multipart/form-data request that sends the body to the URL.
    init(url: URL, body: some Encodable) throws {
        self.init(url: url)

        let boundary = UUID().uuidString

        addValue("multipart/form-data; charset=utf-8; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        httpBody = try convertToHttpBody(request: body, boundary: boundary)
    }
}

// MARK: - Private Methods

private extension URLRequest {
    typealias MultipartObject = [String: Any]

    func convertToHttpBody(request: some Encodable, boundary: String) throws -> Data {
        guard
            let requestData = try? JSONEncoder().encode(request),
            let jsonObject = try? JSONSerialization.jsonObject(with: requestData),
            let multipartObject = jsonObject as? MultipartObject
        else {
            throw MultipartError.decodeRequest
        }

        var httpBody = Data()

        guard let endPart = "--\(boundary)--".data(using: .utf8) else {
            throw MultipartError.internal
        }

        let bodyPart = try convertToBodyPart(from: multipartObject, boundary: boundary)

        httpBody.append(bodyPart)
        httpBody.append(endPart)

        return httpBody
    }

    func convertToBodyPart(from multipartObject: MultipartObject, boundary: String) throws -> Data {
        try multipartObject.map { key, value in
            switch value {
            case let valueArray as [MultipartObject]:
                return
                    try valueArray
                        .enumerated()
                        .map { index, element in
                            guard
                                let file = try? File(dictionary: element),
                                let data = try? convertToFormDataField(name: "\(key)[]", file: file, boundary: boundary)
                            else {
                                return try convertToArrayFormField(
                                    rootName: "\(key)[\(index)]",
                                    valueObject: element,
                                    boundary: boundary,
                                )
                            }
                            return data
                        }
                        .reduce(into: Data()) { $0.append($1) }
            case let valueDict as MultipartObject:
                if let file = try? File(dictionary: valueDict) {
                    return try convertToFormDataField(name: key, file: file, boundary: boundary)
                }
                return try convertToBodyPart(from: valueDict, boundary: boundary)
            case let valueArrayAny as [Any]:
                return
                    try valueArrayAny
                        .map {
                            try convertToFormField(name: "\(key)[]", value: "\($0)", boundary: boundary)
                        }
                        .reduce(into: Data()) {
                            $0.append($1)
                        }
            default:
                return try convertToFormField(name: key, value: "\(value)", boundary: boundary)
            }
        }
        .reduce(into: Data()) {
            $0.append($1)
        }
    }

    func convertToArrayFormField(rootName: String, valueObject: MultipartObject, boundary: String) throws -> Data {
        try valueObject
            .map { key, value in
                switch value {
                case let value as MultipartObject:
                    try convertToArrayFormField(rootName: "\(rootName)[\(key)]", valueObject: value, boundary: boundary)
                default:
                    try convertToFormField(name: "\(rootName)[\(key)]", value: "\(value)", boundary: boundary)
                }
            }
            .reduce(into: Data()) {
                $0.append($1)
            }
    }

    func convertToFormField(name: String, value: String, boundary: String) throws -> Data {
        let body = "--\(boundary)\r\nContent-Disposition: form-data; name=\"\(name)\"\r\n\r\n\(value)\r\n"

        guard let body = body.data(using: .utf8) else {
            throw MultipartError.encodeFormField
        }

        return body
    }

    func convertToFormDataField(name: String, file: File, boundary: String) throws -> Data {
        let header = "--\(boundary)\r\n"
        let desposition = "Content-Disposition: form-data; name=\"\(name)\"; filename=\"\(file.name)\"\r\n"
        let contentType = "Content-Type: \(file.contentType)\r\n\r\n"
        let footer = "\r\n".data(using: .utf8)

        guard
            let header = header.data(using: .utf8),
            let desposition = desposition.data(using: .utf8),
            let contentType = contentType.data(using: .utf8),
            let footer
        else {
            throw MultipartError.encodeFormField
        }

        var result = Data()

        result.append(header)
        result.append(desposition)
        result.append(contentType)
        result.append(file.content)
        result.append(footer)

        return result
    }
}
