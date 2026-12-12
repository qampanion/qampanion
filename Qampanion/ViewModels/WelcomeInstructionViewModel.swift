//
//  WelcomeInstructionViewModel.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import SwiftUI

struct WelcomeInstructionViewModel: Hashable {
    // MARK: Nested Types

    struct Status: Hashable {
        // MARK: Properties

        let type: WelcomeInstructionModels.SetupStatusType
        let statusText: String
        let detailText: String?

        // MARK: Computed Properties

        var statusColor: Color {
            type.color
        }
    }

    // MARK: Properties

    let dependenciesStatus: Status
    let devicesStatus: Status
    let bundlesStatus: Status
}
