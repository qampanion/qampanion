//
//  Console.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import Foundation
import QampanionCore

struct Console: Sendable {
    func info(_ message: String) {
        print(message)
        fflush(nil)
    }

    func output<Value: Encodable>(
        _ value: Value,
        arguments: JSONOutputGroupArguments,
        encoder: JSONEncoder = .qampanion,
        text: () -> String,
    ) throws {
        if arguments.isJSON {
            info(try value.jsonString(using: encoder))
        } else {
            info(text())
        }
    }

    func timestamped(_ message: String) {
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        print("\(timestamp) | \(message)")
        fflush(nil)
    }

    func error(_ message: String) {
        FileHandle.standardError.write(Data((message + "\n").utf8))
    }
}
