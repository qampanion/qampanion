//
//  UpdateExcludedZoneCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import CoreGraphics
import Foundation
import QampanionCore

struct UpdateExcludedZoneCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "update-excluded-zone",
        abstract: "Update an existing excluded zone in a test case",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "ID of the test case")
    var testCaseID: UUID

    @Option(name: .long, help: "ID of the excluded zone to update")
    var zoneID: UUID

    @Option(name: .long, help: "New description of the excluded zone")
    var description: String?

    @Option(name: .customLong("x"), help: "New X coordinate of the zone")
    var coordinateX: Int?

    @Option(name: .customLong("y"), help: "New Y coordinate of the zone")
    var coordinateY: Int?

    @Option(name: .long, help: "New width of the zone")
    var width: Int?

    @Option(name: .long, help: "New height of the zone")
    var height: Int?

    @Flag(name: .customLong("enabled"), help: "Enable the excluded zone")
    var isEnabled: Bool = false

    @Flag(name: .customLong("no-enabled"), help: "Disable the excluded zone")
    var isDisabled: Bool = false

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    mutating func validate() throws {
        if isEnabled, isDisabled {
            throw ValidationError("Pass either --enabled or --no-enabled, not both.")
        }

        let hasFieldUpdates =
            description != nil || coordinateX != nil || coordinateY != nil
                || width != nil || height != nil || isEnabled || isDisabled

        if !hasFieldUpdates {
            throw ValidationError(
                "Nothing to update. Pass at least one of: --description, --x, --y, "
                    + "--width, --height, --enabled, --no-enabled."
            )
        }
    }

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let url = projectArguments.url
        var project = try await projectManager.load(at: url)

        var testCase = try project.testCase(id: testCaseID)

        let zone = try testCase.updateExcludedZones(withID: zoneID) { zones in
            guard let index = zones.firstIndex(where: { $0.id == zoneID }) else { return zones }

            var updatedZones = zones
            var zone = updatedZones[index]
            applyUpdates(to: &zone)
            updatedZones[index] = zone
            return updatedZones
        }

        try await project.save(testCase: testCase, using: projectManager, at: url)

        try console.output(zone, arguments: jsonArguments) {
            "\(zone.id) | \(zone.description) | \(zone.type.rawValue)"
        }
    }
}

private extension UpdateExcludedZoneCommand {
    func applyUpdates(to zone: inout ExcludedZone) {
        if let description {
            zone.description = description
        }
        if let coordinateX {
            zone.position = CGPoint(x: CGFloat(coordinateX), y: zone.position.y)
        }
        if let coordinateY {
            zone.position = CGPoint(x: zone.position.x, y: CGFloat(coordinateY))
        }
        if let width {
            zone.size = CGSize(width: CGFloat(width), height: zone.size.height)
        }
        if let height {
            zone.size = CGSize(width: zone.size.width, height: CGFloat(height))
        }
        if isEnabled {
            zone.isEnabled = true
        }
        if isDisabled {
            zone.isEnabled = false
        }
    }
}
