//
//  CreateNetworkRequestStepCommand.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import ArgumentParser
import Foundation
import QampanionCore

struct CreateNetworkRequestStepCommand: AsyncParsableCommand {
    // MARK: Static Properties

    static let configuration = CommandConfiguration(
        commandName: "create-network-request-step",
        abstract: "Create a new network request step in an existing test case",
    )

    // MARK: Properties

    @OptionGroup
    var projectArguments: ProjectGroupArguments

    @Option(name: .long, help: "ID of the test case to add the step to")
    var testCaseID: UUID

    @Option(name: .long, help: "Description of the new step")
    var description: String

    @Option(name: .long, help: "Target URL for the request")
    var url: String

    @Option(name: .long, help: "HTTP method")
    var method: NetworkRequestMethod

    @Option(name: .long, help: "Expected HTTP status code")
    var expectedStatusCode: Int = 200

    @Option(name: .long, help: "Request headers as a JSON string")
    var headers: String = ""

    @Option(name: .long, help: "Request body as a JSON string")
    var body: String = ""

    @OptionGroup
    var jsonArguments: JSONOutputGroupArguments

    // MARK: Functions

    func run() async throws {
        let projectManager = QampanionCoreFactory.cli.makeProjectManager()

        let url = projectArguments.url
        var project = try await projectManager.load(at: url)

        var testCase = try project.testCase(id: testCaseID)

        let step = NetworkRequestStep(
            description: description,
            url: self.url,
            method: method,
            headers: headers,
            body: body,
            expectedStatusCode: expectedStatusCode,
            expectedResponseParameters: [],
            isRequired: true,
        )

        testCase.steps.append(.networkRequest(step))
        try await project.save(testCase: testCase, using: projectManager, at: url)

        try console.output(step, arguments: jsonArguments) {
            "\(step.id) | \(step.description) | \(method.rawValue.uppercased()) \(step.url)"
        }
    }
}
