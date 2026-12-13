//
//  DownloadServiceTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import Foundation
import Mockable
@testable import QampanionCore
import Synchronization
import Testing

@Suite("DownloadService")
struct DownloadServiceTests {
    @Test("Should save the whole body and finish the progress at 1 when the status is 200", .timeLimit(.minutes(1)))
    func downloadSavesBodyAndReportsFullProgressWhenStatusIsOK() async throws {
        // given
        let (sut, fileStorageService) = makeSUT()
        let url = try makeURL()
        let destination = URL(filePath: "/tmp/tool.zip")
        let body = Data((0..<150_000).map { UInt8($0 % 251) })
        StubURLProtocol.register(.init(statusCode: 200, body: body), for: url)
        let movedBody = Mutex<Data?>(nil)
        given(fileStorageService).remove(at: .any).willReturn()
        given(fileStorageService).createDirectory(at: .any).willReturn()
        given(fileStorageService).move(from: .any, to: .any).willProduce { source, _ in
            movedBody.withLock { $0 = try? Data(contentsOf: source) }
            try? FileManager.default.removeItem(at: source)
        }
        let progress = Mutex<[Double]>([])

        // when
        try await sut.download(from: url, to: destination) { value in
            progress.withLock { $0.append(value) }
        }

        // then
        verify(fileStorageService).move(from: .any, to: .value(destination)).called(.once)
        #expect(movedBody.withLock { $0 } == body)
        #expect(progress.withLock { $0.last } == 1.0)
    }

    @Test(
        "Should throw downloadFailed and save nothing when the status is not successful",
        .timeLimit(.minutes(1)),
        arguments: [404, 500],
    )
    func downloadThrowsDownloadFailedWhenStatusIsNotSuccessful(statusCode: Int) async throws {
        // given
        let (sut, fileStorageService) = makeSUT()
        let url = try makeURL()
        StubURLProtocol.register(.init(statusCode: statusCode, body: Data("<html>error</html>".utf8)), for: url)

        // when
        await #expect {
            try await sut.download(from: url, to: URL(filePath: "/tmp/tool.zip"))
        } throws: { error in
            guard case .downloadFailed(statusCode) = error as? DownloadServiceError else {
                return false
            }
            return true
        }

        // then
        verify(fileStorageService).move(from: .any, to: .any).called(.never)
    }
}

// MARK: - Helpers

private extension DownloadServiceTests {
    func makeSUT() -> (sut: DownloadService, fileStorageService: MockFileStorageServicing) {
        let fileStorageService = MockFileStorageServicing()
        let sut = DownloadService(fileStorageService: fileStorageService, urlSession: StubURLProtocol.makeSession())
        return (sut, fileStorageService)
    }

    func makeURL() throws -> URL {
        try #require(URL(string: "https://example.com/\(UUID().uuidString)/tool.zip"))
    }
}
