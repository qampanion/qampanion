//
//  RuntimesService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

protocol RuntimesServicing<Parameters>: Sendable {
    associatedtype Parameters: Sendable

    func loadRuntimes() async throws -> [DeviceRuntime]
    func installRuntime(with parameters: Parameters) async throws
}

enum RuntimesServiceError: ServiceError, Sendable {
    case runtimesNotFound
    case decodingFailed
    case installationFailed
    case unsupportedOperatingSystem

    // MARK: Computed Properties

    var errorMessage: String {
        switch self {
        case .runtimesNotFound:
            localized("Runtimes.Error.RuntimesNotFound")
        case .decodingFailed:
            localized("Runtimes.Error.DecodingFailed")
        case .installationFailed:
            localized("Runtimes.Error.InstallationFailed")
        case .unsupportedOperatingSystem:
            localized("Runtimes.Error.UnsupportedOperatingSystem")
        }
    }

    var underlyingError: Error? {
        nil
    }
}
