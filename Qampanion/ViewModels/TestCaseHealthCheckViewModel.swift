//
//  TestCaseHealthCheckViewModel.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct TestCaseHealthCheckViewModel: Equatable, Sendable {
    let operatingSystem: LocalizedStringResource
    let deviceSize: LocalizedStringResource
    let warningMessage: LocalizedStringResource?
}

// MARK: - Snapshots Metadata

extension TestCaseHealthCheckViewModel {
    init?(snapshotsMetadata: [SnapshotMetadata]) {
        guard let sourceSnapshotMetadata = snapshotsMetadata.first else { return nil }

        let width: Int = Int(sourceSnapshotMetadata.size.width)
        let height: Int = Int(sourceSnapshotMetadata.size.height)

        self.init(
            operatingSystem: "Scene.TestCaseDetails.HealthCheck.OperatingSystem_\(sourceSnapshotMetadata.operatingSystem.displayName)",
            deviceSize: "Scene.TestCaseDetails.HealthCheck.DeviceSize_\(width.description)_\(height.description)",
            warningMessage: snapshotsMetadata.count > 1
                ? "Scene.TestCaseDetails.HealthCheck.MultipleSnapshotsWarning" : nil,
        )
    }
}
