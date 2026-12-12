//
//  ProcessService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Mockable

@_implementationOnly import Subprocess

@Mockable
protocol ProcessServicing: Sendable {
    @discardableResult
    func perform(_ type: ProcessType, with arguments: [String]) async throws(ProcessServiceError) -> String

    @discardableResult
    func perform(_ type: ProcessType, with arguments: [String], input: String) async throws(ProcessServiceError)
        -> String

    @discardableResult
    func perform(_ type: ProcessType, with arguments: [String], timeout: Duration) async throws(ProcessServiceError)
        -> String

    func performData(_ type: ProcessType, with arguments: [String]) async throws(ProcessServiceError) -> Data

    func stream(
        _ type: ProcessType,
        with arguments: [String],
        onOutput: @escaping (Data) async throws -> Void,
    ) async throws(ProcessServiceError)
}

enum ProcessServiceError: ServiceError, Sendable {
    case `internal`(Error)
    case readDataFailed
    case processExecutionFailed(exitCode: Int, output: String)
    case timedOut

    // MARK: Computed Properties

    var errorMessage: String {
        switch self {
        case let .internal(error):
            error.localizedDescription
        case .readDataFailed:
            localized("Process.Error.ReadDataFailed")
        case let .processExecutionFailed(exitCode, output):
            localized("Process.Error.ProcessExecutionFailed_\(exitCode.description)_\(output)")
        case .timedOut:
            localized("Process.Error.TimedOut")
        }
    }

    var underlyingError: Error? {
        if case let .internal(error) = self {
            return error
        }
        return nil
    }
}
