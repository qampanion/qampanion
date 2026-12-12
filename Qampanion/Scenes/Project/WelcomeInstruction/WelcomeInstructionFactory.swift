//
//  WelcomeInstructionFactory.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct WelcomeInstructionFactory: SceneFactory {
    // MARK: Nested Types

    struct Context {}

    // MARK: Static Functions

    static func build(with context: Context) -> some View {
        @InjectDependency
        var testCaseProvider: TestCaseProviding
        @InjectDependency
        var coreSystemUtilitiesManager: QampanionSystemUtilitiesManaging
        @InjectDependency
        var coreDevicesManager: QampanionDevicesManaging
        @InjectDependency
        var coreBundlesManager: QampanionBundlesManaging
        @InjectDependency
        var analyticsService: AnalyticsServicing

        let presenter = WelcomeInstructionPresenter(
            testCaseProvider: testCaseProvider,
            coreSystemUtilitiesManager: coreSystemUtilitiesManager,
            coreDevicesManager: coreDevicesManager,
            coreBundlesManager: coreBundlesManager,
            analyticsService: analyticsService,
        )

        return WelcomeInstructionView(presenter: presenter)
    }
}
