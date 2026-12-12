//
//  TestCaseDefaultValuesViewModel.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import Foundation

struct TestCaseDefaultValuesViewModel: Hashable {
    var snapshotThreshold: Int
    var excludedZones: [ExcludedZoneViewModel]
}
