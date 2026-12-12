//
//  AppleRuntimesService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct AppleRuntimesService: RuntimesServicing {
    // MARK: Nested Types

    enum Parameters: String {
        case ios = "iOS"
        case watchos = "watchOS"
    }

    // MARK: Properties

    private let processService: ProcessServicing
    private let decoder: JSONDecoder

    // MARK: Lifecycle

    init(
        processService: ProcessServicing,
        decoder: JSONDecoder = JSONDecoder(),
    ) {
        self.processService = processService
        self.decoder = decoder
    }

    // MARK: Functions

    func loadRuntimes() async throws -> [DeviceRuntime] {
        let arguments = ["simctl", "list", "runtimes", "--json"]
        let output = try await processService.perform(.xcrun, with: arguments)

        guard let data = output.data(using: .utf8) else {
            return []
        }

        let response = try decoder.decode(AppleDeviceRuntime.self, from: data)
        var identifiers = Set<String>()

        let runtimes: [DeviceRuntime] = response.runtimes.compactMap { runtime in
            guard let operatingSystem = OperatingSystem(rawValue: runtime.platform.lowercased()),
                  identifiers.insert(runtime.identifier).inserted
            else {
                return nil
            }

            return DeviceRuntime(
                id: runtime.identifier,
                name: runtime.name,
                supportedDevices: runtime.supportedDeviceTypes.map {
                    DeviceRuntime.SupportedDevice(id: $0.identifier, name: $0.name)
                },
                operatingSystem: operatingSystem,
            )
        }

        return runtimes
    }

    func installRuntime(with parameters: Parameters) async throws {
        let arguments = ["-downloadPlatform", parameters.rawValue]
        let output = try await processService.perform(.xcodebuild, with: arguments)
        let lowercasedOutput = output.lowercased()

        if lowercasedOutput.contains("error") || lowercasedOutput.contains("failed")
            || lowercasedOutput.contains("unable") {
            throw RuntimesServiceError.installationFailed
        }
    }
}
