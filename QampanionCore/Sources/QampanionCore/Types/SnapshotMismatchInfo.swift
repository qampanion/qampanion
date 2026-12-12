//
//  SnapshotMismatchInfo.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import CoreGraphics
import Foundation

public struct SnapshotMismatchInfo: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let original: CGImage?
    public let actual: CGImage?
    public let diff: CGImage
}
