//
//  SnapshotData.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct SnapshotData: Hashable, Sendable {
    public let data: Data
    public let size: CGSize
    public let operatingSystem: OperatingSystem
    public let createdDate: Date
}

// MARK: - SnapshotData + SnapshotMetadata

extension SnapshotData {
    var metadata: SnapshotMetadata {
        SnapshotMetadata(size: size, operatingSystem: operatingSystem, createdDate: createdDate)
    }

    init(data: Data, metadata: SnapshotMetadata) {
        self.init(
            data: data,
            size: metadata.size,
            operatingSystem: metadata.operatingSystem,
            createdDate: metadata.createdDate,
        )
    }
}
