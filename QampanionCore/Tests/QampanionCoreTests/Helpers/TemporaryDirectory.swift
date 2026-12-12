//
//  TemporaryDirectory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import Foundation

struct TemporaryDirectory: Sendable {
    // MARK: Properties

    let url: URL

    // MARK: Lifecycle

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    // MARK: Functions

    func remove() {
        try? FileManager.default.removeItem(at: url)
    }
}
