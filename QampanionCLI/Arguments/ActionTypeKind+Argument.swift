//
//  ActionTypeKind+Argument.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

extension ActionType.Kind: @retroactive ExpressibleByArgument {
    public init?(argument: String) {
        guard let kind = Self.allCases.first(where: { $0.rawValue.caseInsensitiveCompare(argument) == .orderedSame })
        else {
            return nil
        }

        self = kind
    }
}
