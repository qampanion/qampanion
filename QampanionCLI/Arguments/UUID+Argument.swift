//
//  UUID+Argument.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import ArgumentParser
import Foundation

extension UUID: @retroactive ExpressibleByArgument {
    public init?(argument: String) {
        self.init(uuidString: argument)
    }
}
