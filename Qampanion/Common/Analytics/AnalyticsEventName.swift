//
//  AnalyticsEventName.swift
//  Qampanion
//
//  Created by Vladimir Pchelyakov on 09.12.2026.
//

import Foundation

enum AnalyticsEventName: String {
    case appLaunched = "app_launched"
    case projectCreated = "project_created"
    case testCaseCreated = "test_case_created"
    case stepCreated = "step_created"
    case stepDebugLaunched = "step_debug_launched"
    case snapshotCreated = "snapshot_created"
    case actionAdded = "action_added"
    case actionUpdated = "action_updated"
    case excludedZoneAdded = "excluded_zone_added"
    case testPlanCreated = "test_plan_created"
    case testCaseAddedToPlan = "test_case_added_to_plan"
    case testExecutionStarted = "test_execution_started"
    case testExecutionCompleted = "test_execution_completed"
    case deviceCreated = "device_created"
    case bundleAdded = "bundle_added"
    case dependencyInstallationStarted = "dependency_installation_started"
    case dependencyInstallationCompleted = "dependency_installation_completed"
    case dependencyScreenSystemHealthChecked = "dependency_screen_system_health_checked"
    case welcomeInstructionOpened = "welcome_instruction_opened"
    case flowMapOpened = "flow_map_opened"
    case reportGenerated = "report_generated"
    case reportOpened = "report_opened"
}
