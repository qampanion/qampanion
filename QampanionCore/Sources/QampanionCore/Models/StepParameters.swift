//
//  StepParameters.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

public struct StepParameters: Codable, Hashable, Sendable {
    // MARK: Properties

    public var snapshotCompareThreshold: Int
    public var isRequiredStep: Bool

    // MARK: Lifecycle

    public init(
        snapshotCompareThreshold: Int = 100,
        isRequiredStep: Bool = true,
    ) {
        self.snapshotCompareThreshold = snapshotCompareThreshold
        self.isRequiredStep = isRequiredStep
    }
}
