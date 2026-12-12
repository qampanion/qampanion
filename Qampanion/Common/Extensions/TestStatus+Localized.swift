//
//  TestStatus+Localized.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

extension TestStatus {
    var localized: LocalizedStringResource {
        switch self {
        case .waiting:
            LocalizedStringResource("Common.TestStatus.Waiting")
        case .running:
            LocalizedStringResource("Common.TestStatus.Running")
        case .skipped:
            LocalizedStringResource("Common.TestStatus.Skipped")
        case .passed:
            LocalizedStringResource("Common.TestStatus.Passed")
        case .failed:
            LocalizedStringResource("Common.TestStatus.Failed")
        case .cancelled:
            LocalizedStringResource("Common.TestStatus.Cancelled")
        case .selfHealing:
            LocalizedStringResource("Common.TestStatus.SelfHealing")
        }
    }
}
