//
//  SnapshotVisualEditorFactory.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct SnapshotVisualEditorFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {
        let testCaseID: TestCase.ID
        let stepID: DefaultStep.ID
        let configurableItem: SnapshotVisualEditorModels.ConfigurableItem
        let onDataChange: (SnapshotVisualEditorModels.ConfigurableItem) async -> Void
        let onCancel: () -> Void
    }

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var stepProvider: StepProviding

        let presenter = SnapshotVisualEditorPresenter(
            testCaseID: context.testCaseID,
            stepID: context.stepID,
            configurableItem: context.configurableItem,
            stepProvider: stepProvider,
            snapshotSize: StorageWrapper(.local(UserDefaultsKey.snapshotSize.rawValue), value: .zero),
        )

        return SnapshotVisualEditorView(
            presenter: presenter,
            configurableItem: context.configurableItem,
            onDataChange: context.onDataChange,
            onCancel: context.onCancel,
        )
    }
}
