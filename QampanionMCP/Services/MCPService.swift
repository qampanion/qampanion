//
//  MCPService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import MCP
import ServiceLifecycle

struct MCPService: Service {
    // MARK: Properties

    private let server: Server
    private let transport: Transport
    private let settleDelay: Duration = .milliseconds(200)
    private let inFlight = InFlightCalls()

    // MARK: Lifecycle

    init(server: Server, transport: Transport) {
        self.server = server
        self.transport = transport
    }

    // MARK: Functions

    func run() async throws {
        let tools: [any MCPTool] = [
            CheckDependenciesTool(),
            GetDevicesTool(),
            GetRuntimesTool(),
            CreateDeviceTool(),
            GetTestCasesTool(),
            GetTestCaseTool(),
            GetTestPlansTool(),
            CreateTestPlanTool(),
            UpdateTestPlanTool(),
            DeleteTestPlanTool(),
            GetTestResultTool(),
            RunTestCaseTool(),
            RunTestPlanTool(),
            CreateProjectTool(),
            CreateTestCaseTool(),
            CreateStepTool(),
            CreateLinkedStepTool(),
            CreateActionTool(),
            CreateNetworkRequestStepTool(),
            CreateComparisonParameterTool(),
            CreateScriptStepTool(),
            CreateExcludedZoneTool(),
            UpdateStepTool(),
            DeleteStepTool(),
            UpdateActionTool(),
            DeleteActionTool(),
            UpdateExcludedZoneTool(),
            DeleteExcludedZoneTool(),
            TakeSnapshotTool(),
            GetUIHierarchyTool(),
            PerformActionTool(),
            LaunchAppTool(),
        ]

        await server.withMethodHandler(ListTools.self) { _ in
            ListTools.Result(tools: tools.map(\.tool))
        }

        await server.withMethodHandler(CallTool.self) { params in
            try await inFlight.track {
                guard let tool = tools.first(where: { $0.tool.name == params.name }) else {
                    return CallTool.Result(
                        text: "Unknown tool: \(params.name)",
                        isError: true,
                    )
                }
                return try await tool.handle(params.arguments)
            }
        }

        try await server.start(transport: transport)
        await server.waitUntilCompleted()
        repeat {
            await inFlight.waitUntilIdle()
            try await Task.sleep(for: settleDelay)
        } while await inFlight.hasCalls
    }

    func shutdown() async throws {
        await server.stop()
    }
}
