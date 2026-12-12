//
//  CreateExcludedZoneCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import CoreGraphics
import Foundation
import QampanionCore

struct CreateExcludedZoneCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "create-excluded-zone",
        abstract: "Create a new excluded zone in a step or in a whole test case",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "ID of the test case")
    var testCaseID: UUID

    @Option(name: .long, help: "ID of the step to add the zone to (not required with --global)")
    var stepID: UUID?

    @Option(name: .long, help: "Description of the new excluded zone")
    var description: String

    @Option(name: .customLong("x"), help: "X coordinate of the zone")
    var coordinateX: Int

    @Option(name: .customLong("y"), help: "Y coordinate of the zone")
    var coordinateY: Int

    @Option(name: .long, help: "Width of the zone")
    var width: Int

    @Option(name: .long, help: "Height of the zone")
    var height: Int

    @Flag(name: .customLong("global"), help: "Create a global zone for the whole test case")
    var isGlobal: Bool = false

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    mutating func validate() throws {
        if !isGlobal, stepID == nil {
            throw ValidationError("--step-id is required without --global.")
        }
    }

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let url = projectArguments.url
        var project = try await projectManager.load(at: url)

        var testCase = try project.testCase(id: testCaseID)

        let zone = ExcludedZone(
            description: description,
            position: CGPoint(x: coordinateX, y: coordinateY),
            size: CGSize(width: width, height: height),
            isEnabled: true,
            type: isGlobal ? .global : .local,
        )

        if isGlobal {
            testCase.defaultValues.excludedZones.append(zone)

            for index in testCase.steps.indices {
                guard case .default(var step) = testCase.steps[index],
                      !step.excludedZones.contains(where: { $0.id == zone.id })
                else {
                    continue
                }
                step.excludedZones.append(zone)
                testCase.steps[index] = .default(step)
            }
        } else {
            guard let stepID,
                  let stepIndex = testCase.steps.firstIndex(where: { $0.id == stepID }),
                  case .default(var step) = testCase.steps[stepIndex]
            else {
                throw CLIError("Step '\(stepID?.uuidString ?? "")' not found in test case '\(testCaseID)'.")
            }

            step.excludedZones.append(zone)
            testCase.steps[stepIndex] = .default(step)
        }

        project.testCases[testCaseID.uuidString] = testCase

        try await projectManager.update(project, at: url)

        try console.output(zone, arguments: jsonArguments) {
            "\(zone.id) | \(zone.description) | \(zone.type.rawValue)"
        }
    }
}
