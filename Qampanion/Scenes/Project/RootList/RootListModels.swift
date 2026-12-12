//
//  RootListModels.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

enum RootListModels {
    enum SortOrder: String, CaseIterable, Codable, Sendable {
        case name
        case createdDate
        case updatedDate
    }

    enum SortDirection: String, CaseIterable, Codable, Sendable {
        case ascending
        case descending
    }

    struct DefaultStateViewModel: Hashable {
        let testCases: [RootListItemCellView.ViewModel]
        let testPlans: [RootListItemCellView.ViewModel]
        let sortOrder: SortOrder
        let sortDirection: SortDirection
    }
}

// MARK: - SortOrder + LocalizedTitle

extension RootListModels.SortOrder {
    var localizedTitle: LocalizedStringResource {
        switch self {
        case .name: "Scene.RootList.SortByName"
        case .createdDate: "Scene.RootList.SortByDate"
        case .updatedDate: "Scene.RootList.SortByUpdatedDate"
        }
    }
}

// MARK: - SortDirection + LocalizedTitle

extension RootListModels.SortDirection {
    var localizedTitle: LocalizedStringResource {
        switch self {
        case .ascending: "Scene.RootList.SortAscending"
        case .descending: "Scene.RootList.SortDescending"
        }
    }
}
