//
//  ProjectPackage.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct ProjectPackage: Sendable {
    // MARK: Properties

    let url: URL

    // MARK: Computed Properties

    var projectFileURL: URL {
        url.appending(path: "project.yaml", directoryHint: .notDirectory)
    }

    var snapshotsDirectoryURL: URL {
        url.appending(path: "snapshots", directoryHint: .isDirectory)
    }

    // MARK: Functions

    func snapshotsDirectoryURL(testCaseID: TestCase.ID) -> URL {
        snapshotsDirectoryURL.appending(path: testCaseID.uuidString, directoryHint: .isDirectory)
    }

    func snapshotFileName(stepID: Step.ID) -> String {
        "\(stepID.uuidString).png"
    }

    func snapshotURL(testCaseID: TestCase.ID, stepID: Step.ID) -> URL {
        snapshotsDirectoryURL(testCaseID: testCaseID)
            .appending(path: snapshotFileName(stepID: stepID), directoryHint: .notDirectory)
    }
}
