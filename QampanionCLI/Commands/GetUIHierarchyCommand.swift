//
//  GetUIHierarchyCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct GetUIHierarchyCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "get-ui-hierarchy",
        abstract: "Get list of UI elements from the active screen of a device",
    )

    // MARK: Properties

    @Option(name: .long, help: "ID of the device to get the UI hierarchy from")
    var deviceID: String

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    func run() async throws {
        let devicesManager = QampanionCoreFactory.cli.makeDevicesManager()

        let device = try await devicesManager.device(withID: deviceID)
        try await devicesManager.ensureBooted(device)

        let elements = try await devicesManager.loadUIHierarchy(from: device)

        var outputElements: [OutputElement] = []

        for element in elements.compactMap(OutputElement.init) where element != outputElements.last {
            outputElements.append(element)
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]

        try console.output(outputElements, arguments: jsonArguments, encoder: encoder) {
            let data = outputElements.map {
                "\($0.type) | \($0.name ?? "") | \($0.elementDescription ?? "") | x:\($0.x) y:\($0.y) w:\($0.width) h:\($0.height) | \($0.identifier ?? "")"
            }
            return data.joined(separator: "\n")
        }
    }
}

// MARK: - GetUIHierarchyCommand + OutputElement

private extension GetUIHierarchyCommand {
    struct OutputElement: Encodable, Equatable {
        // MARK: Properties

        let x: Int
        let y: Int
        let width: Int
        let height: Int
        let type: String
        let name: String?
        let elementDescription: String?
        let identifier: String?

        // MARK: Lifecycle

        init?(_ element: UIElement) {
            guard element.width >= 1, element.height >= 1 else { return nil }

            x = Int(element.x.rounded())
            y = Int(element.y.rounded())
            width = Int(element.width.rounded())
            height = Int(element.height.rounded())
            type = element.type
            name = element.name.isEmpty ? nil : element.name
            identifier = element.identifier.isEmpty ? nil : element.identifier

            let isRedundant =
                element.elementDescription.isEmpty
                    || element.elementDescription.caseInsensitiveCompare(element.type) == .orderedSame
                    || element.elementDescription == element.name
            elementDescription = isRedundant ? nil : element.elementDescription
        }
    }
}
