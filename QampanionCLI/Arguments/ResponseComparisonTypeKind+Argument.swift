//
//  ResponseComparisonTypeKind+Argument.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import ArgumentParser
import QampanionCore

extension ResponseComparisonType.Kind: @retroactive ExpressibleByArgument {
    public init?(argument: String) {
        self.init(rawValue: argument.lowercased())
    }
}
