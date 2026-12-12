//
//  TestCaseViewModel.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct TestCaseViewModel: Identifiable, Hashable {
    let id: UUID
    var name: String
    var description: String
    var parameters: TestCaseParametersViewModel
    var defaultValues: TestCaseDefaultValuesViewModel
}
