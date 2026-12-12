//
//  NetworkRequestMethod.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

/// Describes the HTTP method of a network request step.
public enum NetworkRequestMethod: String, CaseIterable, Codable, Hashable, Sendable {
    /// Represents the GET method.
    case get
    /// Represents the POST method.
    case post
    /// Represents the PUT method.
    case put
    /// Represents the DELETE method.
    case delete
    /// Represents the PATCH method.
    case patch
}
