//
//  SFSymbol.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation

struct SFSymbol: Codable, Hashable, Sendable {
    // MARK: Properties

    let name: String

    // MARK: Lifecycle

    private init(systemName: String) {
        name = systemName
    }
}

extension SFSymbol {
    // MARK: - Common

    static let launch = Self(systemName: "play.fill")
    static let debug = Self(systemName: "ladybug.fill")
    static let stop = Self(systemName: "stop.fill")
    static let project = Self(systemName: "cube.box.fill")
    static let search = Self(systemName: "magnifyingglass")
    static let create = Self(systemName: "plus.circle.fill")
    static let open = Self(systemName: "folder")
    static let settings = Self(systemName: "gear")
    static let reportIssue = Self(systemName: "exclamationmark.bubble")
    static let delete = Self(systemName: "trash.fill")
    static let duplicate = Self(systemName: "doc.on.doc.fill")
    static let clear = Self(systemName: "xmark.circle.fill")
    static let arrowRight = Self(systemName: "chevron.right.circle.fill")
    static let arrowDown = Self(systemName: "chevron.down.circle.fill")
    static let arrowDownCirle = Self(systemName: "arrow.down.circle")
    static let sortUp = Self(systemName: "arrowshape.up.fill")
    static let sortDown = Self(systemName: "arrowshape.down.fill")
    static let sortOrder = Self(systemName: "line.3.horizontal.decrease")
    static let navigationForward = Self(systemName: "chevron.right")
    static let refresh = Self(systemName: "arrow.triangle.2.circlepath")
    static let selfHealing = Self(systemName: "stethoscope.circle.fill")
    static let statusSuccess = Self(systemName: "checkmark.circle.fill")
    static let report = Self(systemName: "doc.text")

    // MARK: - Devices

    static let deviceEmpty = Self(systemName: "laptopcomputer.and.iphone")
    static let devicePhone = Self(systemName: "laptopcomputer.and.iphone")
    static let deviceApplePhone = Self(systemName: "iphone")
    static let deviceAppleWatch = Self(systemName: "applewatch")
    static let deviceAndroidPhone = Self(systemName: "smartphone")
    static let deviceMac = Self(systemName: "desktopcomputer")
    static let deviceCheckConnection = Self(systemName: "cable.connector")
    static let permissionGranted = Self(systemName: "checkmark.circle.fill")
    static let permissionMissing = Self(systemName: "exclamationmark.circle.fill")
    static let deviceApp = Self(systemName: "app.fill")
    static let deviceEmptyApp = Self(systemName: "app.dashed")

    // MARK: - Welcome Screen

    static let welcomeCreateProject = Self(systemName: "plus.circle.fill")
    static let welcomeOpenProject = Self(systemName: "arrow.down.circle.fill")
    static let welcomeNetwork = Self(systemName: "network")
    static let welcomeDocumentation = Self(systemName: "book.pages.fill")

    // MARK: - TestCases List Screen

    static let rootListItem = Self(systemName: "diamond.inset.filled")
    static let rootListPlanItem = Self(systemName: "diamond.lefthalf.filled")

    // MARK: - TestCase Details Screen

    static let testCaseDetailsTestActionItem = Self(systemName: "circle.fill")
    static let testCaseDetailsLinedStepItem = Self(systemName: "link")
    static let testCaseDetailsScriptStep = Self(systemName: "terminal")

    // MARK: - DevTools Settings

    static let devToolsSettings = Self(systemName: "wrench.and.screwdriver")
    static let devToolsSystemHealthWarning = Self(systemName: "exclamationmark.triangle.fill")

    // MARK: - Flow Map Screen

    static let flowMapViewList = Self(systemName: "list.bullet")
    static let flowMapViewCanvas = Self(systemName: "point.3.connected.trianglepath.dotted")
    static let flowMapStepWithoutSnapshot = Self(systemName: "photo")
    static let flowMapNetworkRequest = Self(systemName: "network")

    // MARK: - Step Details Screen

    static let stepDetailsInspector = Self(systemName: "sidebar.trailing")
    static let stepDetailsTouchIndicator = Self(systemName: "hand.point.up.braille.fill")

    // MARK: - Snapshot Screen

    static let snapshotUploadPhoto = Self(systemName: "photo.badge.plus")
    static let snapshotCamera = Self(systemName: "camera.shutter.button.fill")
    static let snapshotTapPoint = Self(systemName: "dot.scope")
    static let snapshotResizePoint = Self(systemName: "hand.draw.fill")
    static let snapshotSwipeStartPoint = Self(systemName: "circle.dotted.circle.fill")
    static let snapshotSwipeEndPoint = Self(systemName: "arrow.forward.circle.fill")

    // MARK: - Console Screen

    static let consoleSidebar = Self(systemName: "inset.filled.topleft.topright.bottomhalf.rectangle")
    static let consoleInfo = Self(systemName: "info.circle.fill")
    static let consoleWarning = Self(systemName: "exclamationmark.circle.fill")
    static let consoleError = Self(systemName: "xmark.circle.fill")
    static let consoleCopy = Self(systemName: "doc.on.doc.fill")

    // MARK: - Additional Tools Settings Screen

    static let additionalToolsSettingsTab = Self(systemName: "terminal.fill")
    static let additionalToolsSettingsInfo = Self(systemName: "wrench.and.screwdriver.fill")

    // MARK: - Project Settings Screen

    static let projectSettingsProjectTab = Self(systemName: "cube.box.fill")
    static let projectSettingsDependenciesTab = Self(systemName: "arrow.up.right.bottomleft.rectangle.fill")
    static let projectSettingsDevicesTab = Self(systemName: "ipad.and.iphone")
    static let projectSettingsBuildsTab = Self(systemName: "rectangle.stack.fill")
    static let projectSettingsSelectFile = Self(systemName: "doc.fill.badge.plus")
    static let projectSettingsImportApp = Self(systemName: "square.and.arrow.down.fill")
    static let projectSettingsEnvironmentsEmpty = Self(systemName: "square.fill.and.line.vertical.square.fill")

    // MARK: - Project Status

    static let projectStatusBuildInitial = Self(systemName: "diamond")
    static let projectStatusBuildRunning = Self(systemName: "diamond.inset.filled")
    static let projectStatusBuildCompleted = Self(systemName: "diamond.inset.filled")
    static let projectStatusBuildFailed = Self(systemName: "diamond.inset.filled")
    static let projectStatusHealthCheckFailed = Self(systemName: "exclamationmark.triangle.fill")
    static let projectStatusReinstallApp = Self(systemName: "arrow.2.circlepath")

    // MARK: - Dependencies Settings

    static let dependenciesSettingsResolve = Self(systemName: "arrow.down.app.fill")

    // MARK: - Image Preview

    static let imagePreviewCloseButton = Self(systemName: "xmark.circle.fill")

    // MARK: - Action Type Icons

    static let actionTypeTap = Self(systemName: "hand.rays.fill")
    static let actionTypeTapElement = Self(systemName: "hand.rays.fill")
    static let actionTypeLongPress = Self(systemName: "hand.tap.fill")
    static let actionTypeLongPressElement = Self(systemName: "hand.tap.fill")
    static let actionTypeSwipe = Self(systemName: "hand.draw.fill")
    static let actionTypeEnterText = Self(systemName: "text.cursor")
    static let actionTypeExpectation = Self(systemName: "clock.fill")
    static let actionTypeAssertVisible = Self(systemName: "eye.fill")
    static let actionTypeAssertNotVisible = Self(systemName: "eye.slash.fill")

    // MARK: - Response Comparison Type Icons

    static let responseComparisonTypeWithout = Self(systemName: "circle")
    static let responseComparisonTypeEqual = Self(systemName: "equal")
    static let responseComparisonTypeExists = Self(systemName: "1.magnifyingglass")

    // MARK: - Menu Icons

    static let menuSettings = Self(systemName: "gearshape")
    static let menuCheckUpdates = Self(systemName: "arrow.triangle.2.circlepath")
    static let menuOpenProject = Self(systemName: "folder.badge.plus")
    static let menuCloseProject = Self(systemName: "xmark.circle")
    static let menuToggleConsole = Self(systemName: "terminal")

    // MARK: - Additional Tools
    static let additionalToolsDocumentation = Self(systemName: "book.pages.fill")
    static let additionalToolsSkill = Self(systemName: "book.and.wrench.fill")

    // MARK: - Data Privacy Settings Screen

    static let dataPrivacySettingsTab = Self(systemName: "hand.raised.fill")
}
