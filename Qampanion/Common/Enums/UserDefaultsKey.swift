//
//  UserDefaultsKey.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore

enum UserDefaultsKey: String {
    case recentProjects = "recent_projects"

    case lastOpenedProjectURL = "last_opened_project_url"

    case lastSelectedDeviceID = "last_selected_device_id"

    case lastSelectedBundleID = "last_selected_bundle_id"

    case devices

    case bundles

    case snapshotSize = "snapshot_size"

    case devicePreviewSnapshotSize = "device_preview_snapshot_size"

    case rootListSortOrder = "root_list_sort_order"

    case rootListSortDirection = "root_list_sort_direction"

    case viewCachedActionExpandStates = "view_cached_action_expand_states"

    case viewCachedExcludedZoneExpandStates = "view_cached_excluded_zone_expand_states"

    case viewCachedResponseComparisonExpandStates = "view_cached_response_comparison_expand_states"

    case isAnalyticsEnabled = "is_analytics_enabled"
}
