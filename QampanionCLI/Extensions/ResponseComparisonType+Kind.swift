//
//  ResponseComparisonType+Kind.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import QampanionCore

extension ResponseComparisonType {
    init(kind: Kind, value: String) {
        switch kind {
        case .without:
            self = .without
        case .equal:
            self = .equal(value)
        case .exists:
            self = .exists
        }
    }
}
