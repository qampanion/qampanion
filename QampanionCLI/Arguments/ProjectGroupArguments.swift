//
//  ProjectGroupArguments.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import ArgumentParser
import Foundation

struct ProjectGroupArguments: ParsableArguments {
    // MARK: Properties

    @Option(name: .long, help: "Path to the Qampanion project package (.qpn folder)")
    var project: String

    // MARK: Computed Properties

    var url: URL {
        URL(fileURLWithPath: project)
    }
}
