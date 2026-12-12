//
//  SubprocessService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Logging

@_implementationOnly import Subprocess

struct SubprocessService: ProcessServicing {
    // MARK: Properties

    private let logger: Logger = Logger(SubprocessService.self)

    private let maxBinaryOutputSize: Int = 16_777_216

    /// Subprocess 1.0 does not expose a numeric code for `SubprocessError`.
    private let subprocessErrorExitCode: Int = -1

    // MARK: Functions

    @discardableResult
    func perform(_ type: ProcessType, with arguments: [String]) async throws(ProcessServiceError) -> String {
        try await perform(type, with: arguments, input: "")
    }

    @discardableResult
    func perform(_ type: ProcessType, with arguments: [String], timeout: Duration) async throws(ProcessServiceError)
        -> String {
        do {
            // Cancelling `Subprocess.run` kills the child process, so the group does not wait for a hung process
            return try await withThrowingTaskGroup(of: String?.self) { group in
                group.addTask {
                    try await perform(type, with: arguments)
                }
                group.addTask {
                    try await Task.sleep(for: timeout)
                    return nil
                }
                defer { group.cancelAll() }

                guard let firstResult = try await group.next(), let output = firstResult else {
                    logger.error("Process '\(type)' timed out after \(timeout)")
                    throw ProcessServiceError.timedOut
                }

                return output
            }
        } catch let error as ProcessServiceError {
            throw error
        } catch {
            throw ProcessServiceError.internal(error)
        }
    }

    @discardableResult
    func perform(_ type: ProcessType, with arguments: [String], input: String) async throws(ProcessServiceError)
        -> String {
        logger.info("Executing process '\(type)' with arguments \(arguments)")

        do {
            let input: InputProtocol = input.isEmpty ? .none : .string(input)

            let result = try await Subprocess.run(
                .path(type.path),
                arguments: Arguments(arguments),
                environment: processEnvironment,
                platformOptions: processPlatformOptions,
                input: input,
                output: .string(limit: 5_242_880),
                error: .string(limit: 1_048_576),
            )
            let code = result.terminationStatus.code
            let output = result.standardOutput.trimmingCharacters(in: .whitespacesAndNewlines)

            guard result.terminationStatus.isSuccess else {
                let errorOutput =
                    [result.standardError, result.standardOutput]
                        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .first { !$0.isEmpty } ?? ""
                logger.error("Process '\(type)' failed with code \(code) and output '\(errorOutput)'")
                throw ProcessServiceError.processExecutionFailed(
                    exitCode: result.terminationStatus.code,
                    output: errorOutput,
                )
            }

            logger.info("Process '\(type)' completed with output: \(output)")

            return output
        } catch let error as ProcessServiceError {
            throw error
        } catch let error as SubprocessError {
            logger.error("Process '\(type)' failed with subprocess error: \(error)")
            throw ProcessServiceError.processExecutionFailed(
                exitCode: subprocessErrorExitCode,
                output: error.description,
            )
        } catch {
            logger.error("Process '\(type)' failed with error: \(error)")
            throw ProcessServiceError.internal(error)
        }
    }

    func performData(_ type: ProcessType, with arguments: [String]) async throws(ProcessServiceError) -> Data {
        logger.info("Executing process '\(type)' with arguments \(arguments) for binary output")

        do {
            let result = try await Subprocess.run(
                .path(type.path),
                arguments: Arguments(arguments),
                environment: processEnvironment,
                platformOptions: processPlatformOptions,
                output: .bytes(limit: maxBinaryOutputSize),
                error: .string(limit: 1_048_576),
            )

            guard result.terminationStatus.isSuccess else {
                let errorOutput = result.standardError.trimmingCharacters(in: .whitespacesAndNewlines)
                logger.error(
                    "Process '\(type)' failed with code \(result.terminationStatus.code) and output '\(errorOutput)'"
                )
                throw ProcessServiceError.processExecutionFailed(
                    exitCode: result.terminationStatus.code,
                    output: errorOutput,
                )
            }

            return Data(result.standardOutput)
        } catch let error as ProcessServiceError {
            throw error
        } catch let error as SubprocessError {
            logger.error("Process '\(type)' failed with subprocess error: \(error)")
            throw ProcessServiceError.processExecutionFailed(
                exitCode: subprocessErrorExitCode,
                output: error.description,
            )
        } catch {
            logger.error("Process '\(type)' failed with error: \(error)")
            throw ProcessServiceError.internal(error)
        }
    }

    func stream(
        _ type: ProcessType,
        with arguments: [String],
        onOutput: (Data) async throws -> Void,
    ) async throws(ProcessServiceError) {
        logger.info("Streaming process '\(type)' with arguments \(arguments)")

        do {
            let result = try await Subprocess.run(
                .path(type.path),
                arguments: Arguments(arguments),
                environment: processEnvironment,
                platformOptions: processPlatformOptions,
                input: .none,
                output: .sequence,
                error: .discarded,
            ) { execution in
                for try await buffer in execution.standardOutput {
                    try await onOutput(buffer.withUnsafeBytes { Data($0) })
                }
            }

            guard result.terminationStatus.isSuccess || Task.isCancelled else {
                logger.error("Process '\(type)' stream ended with code \(result.terminationStatus.code)")
                throw ProcessServiceError.processExecutionFailed(
                    exitCode: result.terminationStatus.code,
                    output: "",
                )
            }
        } catch let error as ProcessServiceError {
            throw error
        } catch let error as SubprocessError {
            guard !Task.isCancelled else {
                throw ProcessServiceError.internal(error)
            }
            logger.error("Process '\(type)' failed with subprocess error: \(error)")
            throw ProcessServiceError.processExecutionFailed(
                exitCode: subprocessErrorExitCode,
                output: error.description,
            )
        } catch {
            guard !Task.isCancelled else {
                throw ProcessServiceError.internal(error)
            }
            logger.error("Process '\(type)' failed with error: \(error)")
            throw ProcessServiceError.internal(error)
        }
    }
}

// MARK: - Private Properties

private extension SubprocessService {
    var processEnvironment: Environment {
        .inherit.updating([
            "JAVA_HOME": Environments.SystemUtilitiesPaths.javaHome
        ])
    }

    var processPlatformOptions: PlatformOptions {
        var platformOptions = PlatformOptions()
        platformOptions.qualityOfService = .utility
        platformOptions.processGroupID = 0
        return platformOptions
    }
}
