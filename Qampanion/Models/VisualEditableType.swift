//
//  VisualEditableType.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

enum VisualEditableType: Hashable {
    case action(ActionViewModel)
    case excludedZone(ExcludedZoneViewModel)
}
