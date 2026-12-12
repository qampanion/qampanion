//
//  AICompletion.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct AICompletion<Answer: Sendable>: Sendable {
    let answer: Answer
    let usage: AIUsage?
}
