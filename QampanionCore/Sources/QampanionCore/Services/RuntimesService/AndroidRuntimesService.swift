//
//  AndroidRuntimesService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct AndroidRuntimesService: RuntimesServicing {
    // MARK: Nested Types

    typealias Parameters = Void

    // MARK: Properties

    private let processService: ProcessServicing

    // MARK: Lifecycle

    init(processService: ProcessServicing) {
        self.processService = processService
    }

    // MARK: Functions

    func loadRuntimes() async throws -> [DeviceRuntime] {
        let runtimesOutput = try await processService.perform(.sdkmanager, with: ["--list_installed"])
        let supportedDevicesOutput = try await processService.perform(.avdmanager, with: ["list", "devices"])

        let parsedRuntimes = parseRuntimes(from: runtimesOutput)
        let parsedSupportedDevices = parseSupportedDevices(from: supportedDevicesOutput)

        return
            parsedRuntimes
                .filter {
                    $0.service == "google_apis" && $0.architecture == "arm64-v8a"
                }
                .sorted {
                    $0.name < $1.name
                }
                .map {
                    DeviceRuntime(
                        id: $0.id,
                        name: $0.name,
                        supportedDevices: parsedSupportedDevices,
                        operatingSystem: .android,
                    )
                }
    }

    func installRuntime(with _: Parameters) async throws {
        let yesInput = String(repeating: "y\n", count: 5)
        let output = try await processService.perform(
            .sdkmanager, with: ["system-images;android-34;google_apis;arm64-v8a"], input: yesInput,
        )
        let lowercasedOutput = output.lowercased()

        if lowercasedOutput.contains("error") || lowercasedOutput.contains("failed")
            || lowercasedOutput.contains("unable") {
            throw RuntimesServiceError.installationFailed
        }
    }
}

// MARK: - Private Methods

private extension AndroidRuntimesService {
    func parseRuntimes(from output: String) -> [AndroidDeviceRuntime] {
        let lines =
            output
                .components(separatedBy: .newlines)
                .filter { $0.contains("system-images") }

        return lines.compactMap { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            let id =
                trimmed
                    .components(separatedBy: .whitespaces)
                    .filter { !$0.isEmpty }
                    .first ?? ""

            guard !id.isEmpty else { return nil }

            let components = id.components(separatedBy: ";")

            guard components.count == 4 else {
                return nil
            }

            let name = components[1].trimmingCharacters(in: .whitespaces)
            let service = components[2].trimmingCharacters(in: .whitespaces)
            let architecture = components[3].trimmingCharacters(in: .whitespaces)

            return AndroidDeviceRuntime(id: id, name: name, service: service, architecture: architecture)
        }
    }

    func parseSupportedDevices(from output: String) -> [DeviceRuntime.SupportedDevice] {
        let lines = output.components(separatedBy: .newlines)
        var result: [DeviceRuntime.SupportedDevice] = []
        var currentID: String?
        var currentName: String?

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)

            if trimmed.hasPrefix("id:") {
                let fields = trimmed.components(separatedBy: .whitespaces).filter {
                    !$0.isEmpty
                }

                if fields.count >= 4 {
                    currentID = fields[3].replacingOccurrences(of: "\"", with: "")
                }

                currentName = nil
            } else if let range = trimmed.range(of: "Name: ") {
                currentName = String(trimmed[range.upperBound...]).trimmingCharacters(in: .whitespaces)
            } else if let range = trimmed.range(of: "OEM : ") {
                let oem = String(trimmed[range.upperBound...]).trimmingCharacters(in: .whitespaces)
                if let id = currentID, let name = currentName, oem == "Google", id.hasPrefix("pixel") {
                    result.append(DeviceRuntime.SupportedDevice(id: id, name: name))
                }
            }
        }

        return result
    }
}
