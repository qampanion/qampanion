//
//  QampanionContextMenu+FocusedValues.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import SwiftUI

extension FocusedValues {
    // MARK: - IsProjectProcessingKey
    struct IsProjectProcessingKey: FocusedValueKey {
        typealias Value = Bool
    }

    var isProjectProcessing: Bool? {
        get {
            self[IsProjectProcessingKey.self]
        }
        set {
            self[IsProjectProcessingKey.self] = newValue
        }
    }

    // MARK: - IsProjectWindowActiveKey

    struct IsProjectWindowActiveKey: FocusedValueKey {
        typealias Value = Bool
    }

    var isProjectWindowActive: Bool? {
        get {
            self[IsProjectWindowActiveKey.self]
        }
        set {
            self[IsProjectWindowActiveKey.self] = newValue
        }
    }

    // MARK: - CloseProjectWindowKey

    struct CloseProjectWindowKey: FocusedValueKey {
        typealias Value = () -> Void
    }

    var closeProjectWindow: (() -> Void)? {
        get {
            self[CloseProjectWindowKey.self]
        }
        set {
            self[CloseProjectWindowKey.self] = newValue
        }
    }
}
