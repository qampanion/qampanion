//
//  BundleGroupArguments.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import ArgumentParser
import Foundation

struct BundleGroupArguments: ParsableArguments {
    // MARK: Properties

    @Option(name: .long, help: "URL to the application bundle (local path or remote URL)")
    var bundle: String

    // MARK: Functions

    func resolvedURL() throws -> URL {
        guard bundle.hasPrefix("http://") || bundle.hasPrefix("https://") else {
            return URL(fileURLWithPath: bundle)
        }

        guard let url = URL(string: bundle) else {
            throw CLIError("Invalid bundle URL '\(bundle)'.")
        }

        return url
    }
}
