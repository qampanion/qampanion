//
//  HTTPServerService.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import Foundation
import HTTPTypes
import Hummingbird
import Logging
import MCP
import NIOCore
import ServiceLifecycle

struct HTTPServerService: Service {
    // MARK: Properties

    private let sessionManager: MCPSessionManager
    private let logger: Logger
    private let host: String
    private let port: Int

    // MARK: Lifecycle

    init(sessionManager: MCPSessionManager, host: String, port: Int, logger: Logger) {
        self.sessionManager = sessionManager
        self.host = host
        self.port = port
        self.logger = logger
    }

    // MARK: Functions

    func run() async throws {
        let router = Router()
        router.post("/mcp") { request, _ in try await self.handle(request) }
        router.get("/mcp") { request, _ in try await self.handle(request) }
        router.delete("/mcp") { request, _ in try await self.handle(request) }

        let app = Application(
            router: router,
            configuration: ApplicationConfiguration(address: .hostname(host, port: port)),
            logger: logger,
        )
        try await app.runService()
    }

    func shutdown() async throws {
        await sessionManager.terminateAll()
    }
}

// MARK: - HTTPServerService + Private Methods

private extension HTTPServerService {
    func handle(_ request: Request) async throws -> Response {
        var request = request
        let bodyBuffer = try await request.collectBody(upTo: 1_048_576)

        var headers: [String: String] = [:]
        for field in request.headers {
            headers[field.name.rawName] = field.value
        }

        let mcpRequest = MCP.HTTPRequest(
            method: request.method.rawValue,
            headers: headers,
            body: bodyBuffer.readableBytes > 0 ? Data(bodyBuffer.readableBytesView) : nil,
            path: request.uri.path,
        )
        let mcpResponse = await sessionManager.handle(mcpRequest)

        var responseFields = HTTPFields()
        for (name, value) in mcpResponse.headers {
            if let fieldName = HTTPField.Name(name) {
                responseFields.append(HTTPField(name: fieldName, value: value))
            }
        }

        let status = HTTPResponse.Status(code: mcpResponse.statusCode)

        switch mcpResponse {
        case .stream(let stream, _):
            return Response(
                status: status,
                headers: responseFields,
                body: responseBody(from: stream),
            )
        default:
            guard let body = mcpResponse.bodyData else {
                return Response(status: status, headers: responseFields)
            }
            return Response(
                status: status,
                headers: responseFields,
                body: ResponseBody(byteBuffer: ByteBuffer(bytes: body)),
            )
        }
    }

    func responseBody(from stream: AsyncThrowingStream<Data, Swift.Error>) -> ResponseBody {
        let sendableStream = AsyncStream<Data> { continuation in
            let task = Task {
                do {
                    for try await data in stream {
                        continuation.yield(data)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish()
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }

        return ResponseBody(
            asyncSequence: sendableStream.map { ByteBuffer(bytes: $0) }
        )
    }
}
