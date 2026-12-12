//
//  AIUserPart.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

/// Describes a part of the user message sent to the AI model.
public enum AIUserPart: Sendable {
    case text(String)
    case image(Data, mimeType: String)
    case json(any Encodable & Sendable)
}
