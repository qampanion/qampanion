//
//  Encodable+JSONString.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import Foundation
import QampanionCore

extension Encodable {
    // MARK: Functions

    func jsonString(using encoder: JSONEncoder = .qampanion) throws -> String {
        String(bytes: try encoder.encode(self), encoding: .utf8) ?? ""
    }
}
