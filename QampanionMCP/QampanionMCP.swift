//
//  QampanionMCP.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import ArgumentParser
import Foundation
import Logging
import MCP
import ServiceLifecycle
import UnixSignals

@main
struct QampanionMCP: AsyncParsableCommand {
    // MARK: Static Computed Properties

    static var configuration: CommandConfiguration {
        CommandConfiguration(
            commandName: "QampanionMCP",
            abstract: "Qampanion MCP server",
            version: Bundle.main.shortVersion,
        )
    }

    // MARK: Properties

    @Option(help: "Transport to use: stdio or http")
    var transport: TransportKind = .stdio

    @Option(help: "Host to bind in http mode. Use 0.0.0.0 to listen on all interfaces")
    var host: String = "127.0.0.1"

    @Option(help: "Port to bind in http mode")
    var port: Int = 8080

    // MARK: Functions

    mutating func run() async throws {
        let logger = Logger(label: "com.qampanion.mcp")

        let server = Server(
            name: "QampanionMCP",
            version: Bundle.main.shortVersion,
            capabilities: Server.Capabilities(
                prompts: Server.Capabilities.Prompts(listChanged: true),
                resources: Server.Capabilities.Resources(subscribe: true, listChanged: true),
                tools: Server.Capabilities.Tools(listChanged: true),
            ),
        )

        let serviceConfigurations: [ServiceGroupConfiguration.ServiceConfiguration]
        switch transport {
        case .stdio:
            let transport = StdioTransport(logger: logger)
            serviceConfigurations = [
                ServiceGroupConfiguration.ServiceConfiguration(
                    service: MCPService(server: server, transport: transport),
                    successTerminationBehavior: .gracefullyShutdownGroup,
                )
            ]
        case .http:
            let sessionManager = MCPSessionManager(logger: logger)
            serviceConfigurations = [
                ServiceGroupConfiguration.ServiceConfiguration(
                    service: HTTPServerService(
                        sessionManager: sessionManager,
                        host: host,
                        port: port,
                        logger: logger,
                    )
                )
            ]
        }

        let serviceGroup = ServiceGroup(
            configuration: ServiceGroupConfiguration(
                services: serviceConfigurations,
                gracefulShutdownSignals: [.sigterm, .sigint],
                logger: logger,
            )
        )

        try await serviceGroup.run()
    }
}
