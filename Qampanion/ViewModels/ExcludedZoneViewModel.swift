//
//  ExcludedZoneViewModel.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import QampanionCore

struct ExcludedZoneViewModel: Identifiable, Hashable {
    // MARK: Properties

    let id: UUID
    var description: String
    var positionX: Int
    var positionY: Int
    var sizeWidth: Int
    var sizeHeight: Int
    let isEnabled: Bool

    // MARK: Computed Properties

    var position: CGPoint {
        get {
            CGPoint(x: positionX, y: positionY)
        }
        set {
            positionX = Int(newValue.x.rounded())
            positionY = Int(newValue.y.rounded())
        }
    }

    var size: CGSize {
        get {
            CGSize(width: sizeWidth, height: sizeHeight)
        }
        set {
            sizeWidth = Int(newValue.width.rounded())
            sizeHeight = Int(newValue.height.rounded())
        }
    }

    // MARK: Lifecycle

    init(
        id: UUID,
        description: String,
        positionX: Int,
        positionY: Int,
        sizeWidth: Int,
        sizeHeight: Int,
        isEnabled: Bool,
    ) {
        self.id = id
        self.description = description
        self.positionX = positionX
        self.positionY = positionY
        self.sizeWidth = sizeWidth
        self.sizeHeight = sizeHeight
        self.isEnabled = isEnabled
    }

    init(from zone: ExcludedZone) {
        id = zone.id
        description = zone.description
        positionX = Int(zone.position.x)
        positionY = Int(zone.position.y)
        sizeWidth = Int(zone.size.width)
        sizeHeight = Int(zone.size.height)
        isEnabled = zone.isEnabled
    }
}
