//
//  DependenciesInstallStatusStore.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 10.12.2026.
//

import Foundation
import QampanionCore

struct DependenciesInstallStatusStore {
    // MARK: Properties

    let directoryURL: URL

    // MARK: Computed Properties

    var fileURL: URL {
        directoryURL.appending(path: "dependencies.json")
    }

    // MARK: Functions

    func load() -> DependenciesInstallStatus? {
        guard let data = try? Data(contentsOf: fileURL) else {
            return nil
        }

        return try? JSONDecoder.qampanion.decode(DependenciesInstallStatus.self, from: data)
    }

    func save(_ status: DependenciesInstallStatus) throws {
        try FileManager.default.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true,
        )

        let data = try JSONEncoder.qampanion.encode(status)
        try data.write(to: fileURL, options: .atomic)
    }

    func saveIgnoringFailure(_ status: DependenciesInstallStatus) {
        try? save(status)
    }
}
