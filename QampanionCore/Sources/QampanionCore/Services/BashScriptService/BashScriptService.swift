//
//  BashScriptService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct BashScriptService: BashScriptServicing {
    // MARK: Properties

    private let processService: ProcessServicing

    // MARK: Lifecycle

    init(processService: ProcessServicing) {
        self.processService = processService
    }

    // MARK: Functions

    func run(
        script: String,
        environments: [ProjectEnvironment],
    ) async throws(BashScriptServiceError) -> String {
        let substitutedScript = script.substituting(environments: environments)

        do {
            return try await processService.perform(.bash, with: [], input: substitutedScript)
        } catch {
            throw BashScriptServiceError.executionFailed(error.errorMessage)
        }
    }
}
