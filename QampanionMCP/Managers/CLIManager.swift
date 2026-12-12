//
//  CLIManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import Foundation

struct CLIManager: Sendable {
    // MARK: Properties

    private let cliURL: URL

    // MARK: Lifecycle

    init() {
        let executableURL = Bundle.main.executableURL ?? URL(fileURLWithPath: ProcessInfo.processInfo.arguments[0])
        cliURL =
            executableURL
                .resolvingSymlinksInPath()
                .deletingLastPathComponent()
                .appendingPathComponent("QampanionCLI")
    }

    // MARK: Functions

    func run(_ arguments: [String]) async throws -> CLIOutput {
        let process = Process()
        let outputPipe = Pipe()
        let errorPipe = Pipe()
        let (exitStatuses, exitContinuation) = AsyncStream<Int32>.makeStream()

        process.executableURL = cliURL
        process.arguments = arguments
        process.standardOutput = outputPipe
        process.standardError = errorPipe
        process.terminationHandler = { process in
            exitContinuation.yield(process.terminationStatus)
            exitContinuation.finish()
        }

        try process.run()

        async let standardOutput = readToEnd(outputPipe.fileHandleForReading)
        async let standardError = readToEnd(errorPipe.fileHandleForReading)

        let output = await CLIOutput(standardOutput: standardOutput, standardError: standardError)
        var status: Int32 = 0
        for await exitStatus in exitStatuses {
            status = exitStatus
        }

        if status != 0 {
            throw MCPCLIError.failed(output)
        }
        return output
    }
}

// MARK: - Private Methods

private extension CLIManager {
    func readToEnd(_ handle: FileHandle) async -> String {
        let chunks = AsyncStream<Data> { continuation in
            handle.readabilityHandler = { handle in
                let data = handle.availableData
                if data.isEmpty {
                    handle.readabilityHandler = nil
                    continuation.finish()
                } else {
                    continuation.yield(data)
                }
            }
        }

        var data = Data()
        for await chunk in chunks {
            data.append(chunk)
        }
        return String(bytes: data, encoding: .utf8) ?? ""
    }
}
