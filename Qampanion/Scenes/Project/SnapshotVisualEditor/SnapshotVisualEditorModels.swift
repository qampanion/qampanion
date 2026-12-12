//
//  SnapshotVisualEditorModels.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum SnapshotVisualEditorModels {
    enum ConfigurableItem: Hashable, Identifiable {
        case action(ActionViewModel)
        case excludedZone(ExcludedZoneViewModel)

        // MARK: Computed Properties

        var id: UUID {
            switch self {
            case let .action(action):
                return action.id
            case let .excludedZone(zone):
                return zone.id
            }
        }
    }
}
