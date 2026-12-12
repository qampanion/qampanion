//
//  NetworkRequestStep.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// A step that sends an HTTP network request and validates the response status code.
public struct NetworkRequestStep: StepGroup {
    // MARK: Properties

    /// The unique identifier of the step.
    public let id: UUID
    /// A human-readable description of the step.
    public var description: String
    /// The target URL for the request.
    public var url: String
    /// The HTTP method used for the request.
    public var method: NetworkRequestMethod
    /// Request headers encoded as a JSON string.
    public var headers: String
    /// Request body encoded as a JSON string.
    public var body: String
    /// The HTTP status code expected in the response.
    public var expectedStatusCode: Int
    /// The response parameters to validate after receiving the response.
    public var expectedResponseParameters: [ResponseComparisonParameter]
    /// Whether the step is required. If `false`, a failure is ignored and execution continues.
    public var isRequired: Bool

    // MARK: Lifecycle

    /// Creates a network request step.
    ///
    /// - Parameters:
    ///   - id: The unique identifier. Defaults to a new `UUID`.
    ///   - description: A human-readable description of the step.
    ///   - url: The target URL for the request.
    ///   - method: The HTTP method.
    ///   - headers: Request headers as a JSON string.
    ///   - body: Request body as a JSON string.
    ///   - expectedStatusCode: The HTTP status code expected in the response.
    ///   - expectedResponseParameters: The response parameters to validate. Defaults to empty.
    ///   - isRequired: Whether the step is required. Defaults to `true`.
    public init(
        id: UUID = UUID(),
        description: String,
        url: String,
        method: NetworkRequestMethod,
        headers: String,
        body: String,
        expectedStatusCode: Int,
        expectedResponseParameters: [ResponseComparisonParameter],
        isRequired: Bool = true,
    ) {
        self.id = id
        self.description = description
        self.url = url
        self.method = method
        self.headers = headers
        self.body = body
        self.expectedStatusCode = expectedStatusCode
        self.expectedResponseParameters = expectedResponseParameters
        self.isRequired = isRequired
    }
}

// MARK: - NetworkRequestStep + Duplicating

extension NetworkRequestStep: Duplicating {
    public func duplicated() -> NetworkRequestStep {
        NetworkRequestStep(
            description: description,
            url: url,
            method: method,
            headers: headers,
            body: body,
            expectedStatusCode: expectedStatusCode,
            expectedResponseParameters: expectedResponseParameters.map { $0.duplicated() },
            isRequired: isRequired,
        )
    }
}
