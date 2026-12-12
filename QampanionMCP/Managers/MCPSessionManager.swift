//
//  MCPSessionManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import Foundation
import Logging
import MCP
import ServiceLifecycle

actor MCPSessionManager {
    // MARK: Nested Types

    fileprivate struct Session {
        let transport: StatefulHTTPServerTransport
        let service: MCPService
        let task: Task<Void, Error>
    }

    // MARK: Properties

    private let logger: Logger

    private var sessions: [String: Session] = [:]

    // MARK: Lifecycle

    init(logger: Logger) {
        self.logger = logger
    }

    // MARK: Functions

    func handle(_ request: MCP.HTTPRequest) async -> MCP.HTTPResponse {
        if let sessionID = request.header(HTTPHeaderName.sessionID),
           let session = sessions[sessionID] {
            let response = await session.transport.handleRequest(request)
            if request.method.uppercased() == "DELETE" {
                await terminate(session)
                sessions.removeValue(forKey: sessionID)
            }
            return response
        }

        let session = await createSession()
        let response = await session.transport.handleRequest(request)

        if let sessionID = response.headers[HTTPHeaderName.sessionID] {
            sessions[sessionID] = session
            logger.info("Session created", metadata: ["sessionID": "\(sessionID)"])
        } else {
            await terminate(session)
        }

        return response
    }

    func terminateAll() async {
        for (_, session) in sessions {
            await terminate(session)
        }
        sessions.removeAll()
    }
}

// MARK: - MCPSessionManager + Private Methods

private extension MCPSessionManager {
    func createSession() async -> Session {
        let transport = StatefulHTTPServerTransport(
            validationPipeline: validationPipeline(),
            logger: logger,
        )

        let server = Server(
            name: "QampanionMCP",
            version: Bundle.main.shortVersion,
            capabilities: Server.Capabilities(
                prompts: Server.Capabilities.Prompts(listChanged: true),
                resources: Server.Capabilities.Resources(subscribe: true, listChanged: true),
                tools: Server.Capabilities.Tools(listChanged: true),
            ),
        )

        let service = MCPService(server: server, transport: transport)
        let task = Task<Void, Error> {
            try await service.run()
        }

        try? await Task.sleep(for: .milliseconds(10))

        return Session(transport: transport, service: service, task: task)
    }

    func validationPipeline() -> any HTTPRequestValidationPipeline {
        StandardValidationPipeline(validators: [
            OriginValidator.disabled,
            AcceptHeaderValidator(mode: .sseRequired),
            ContentTypeValidator(),
            ProtocolVersionValidator(),
            SessionValidator(),
        ])
    }

    func terminate(_ session: Session) async {
        do {
            try await session.service.shutdown()
        } catch {
            logger.error("Failed to shutdown session", metadata: ["error": "\(error)"])
        }
        session.task.cancel()
    }
}
