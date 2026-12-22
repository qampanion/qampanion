//
//  MacOSRuntimesService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 21.12.2026.
//

/// Returns no runtimes and installs none, because This Mac needs no runtime.
struct MacOSRuntimesService: RuntimesServicing {
    // MARK: Nested Types

    typealias Parameters = Void

    // MARK: Functions

    func loadRuntimes() async throws -> [DeviceRuntime] {
        []
    }

    func installRuntime(with _: Parameters) async throws {
        throw RuntimesServiceError.unsupportedOperatingSystem
    }
}
