//
//  SelfHealingScreenCache.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

actor SelfHealingScreenCache {
    // MARK: Properties

    private var viewTrees: [Step.ID: [UIElement]] = [:]

    // MARK: Functions

    func store(_ viewTree: [UIElement], for stepID: Step.ID) {
        viewTrees[stepID] = viewTree
    }

    func viewTree(for stepID: Step.ID) -> [UIElement]? {
        viewTrees[stepID]
    }

    func removeAll() {
        viewTrees.removeAll()
    }
}
