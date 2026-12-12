//
//  StubURLProtocol.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import Foundation
import Synchronization

/// Answers requests of a test `URLSession` without a network. Each test registers its own unique URL.
final class StubURLProtocol: URLProtocol {
    // MARK: Nested Types

    struct Stub: Sendable {
        let statusCode: Int
        let body: Data
    }

    struct RecordedRequest: Equatable, Sendable {
        let method: String?
        let headers: [String: String]
        let body: Data?
    }

    // MARK: Static Properties

    private static let stubs = Mutex<[URL: Stub]>([:])
    private static let requests = Mutex<[URL: RecordedRequest]>([:])
    private static let installation = Mutex(false)

    // MARK: Overridden Functions

    override class func canInit(with request: URLRequest) -> Bool {
        guard let url = request.url else { return false }
        return stubs.withLock { $0[url] != nil }
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
        request
    }

    override func startLoading() {
        guard let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL))
            return
        }
        let body = request.httpBody ?? request.httpBodyStream.map { stream in
            var data = Data()
            var buffer = [UInt8](repeating: 0, count: 1024)
            stream.open()
            while stream.hasBytesAvailable {
                let count = stream.read(&buffer, maxLength: buffer.count)
                guard count > 0 else { break }
                data.append(buffer, count: count)
            }
            stream.close()
            return data
        }
        Self.requests.withLock {
            $0[url] = RecordedRequest(
                method: request.httpMethod,
                headers: request.allHTTPHeaderFields ?? [:],
                body: body,
            )
        }

        guard
            let stub = Self.stubs.withLock({ $0[url] }),
            let response = HTTPURLResponse(
                url: url,
                statusCode: stub.statusCode,
                httpVersion: nil,
                headerFields: ["Content-Length": String(stub.body.count)],
            )
        else {
            client?.urlProtocol(self, didFailWithError: URLError(.unsupportedURL))
            return
        }

        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: stub.body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    // MARK: Static Functions

    /// Returns a session that answers only with registered stubs.
    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: configuration)
    }

    static func register(_ stub: Stub, for url: URL) {
        stubs.withLock { $0[url] = stub }
    }

    /// Registers the protocol for `URLSession.shared` once for the whole test process.
    static func installGlobally() {
        installation.withLock { installed in
            guard !installed else { return }
            URLProtocol.registerClass(StubURLProtocol.self)
            installed = true
        }
    }

    static func lastRequest(for url: URL) -> RecordedRequest? {
        requests.withLock { $0[url] }
    }
}
