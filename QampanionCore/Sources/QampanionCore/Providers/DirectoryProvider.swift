//
//  DirectoryProvider.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Mockable

@Mockable
protocol DirectoryProviding: Sendable {
    var cacheDirectoryURL: URL { get }
    var bundlesDirectoryURL: URL { get }
    var logsDirectoryURL: URL { get }
    var outputsDirectoryURL: URL { get }
    var currentLogFileURL: URL { get }
    var toolsDirectoryURL: URL { get }
    var skillsDirectoryURL: URL { get }
    var agentSkillLinkURLs: [URL] { get }
    var secretsFileURL: URL { get }
    var lastAgentResponseLogFileURL: URL { get }
    /// `URL.applicationSupportDirectory/Qampanion/macos-target-app.json`
    var macOSTargetAppFileURL: URL { get }
}

struct DirectoryProvider: DirectoryProviding, Sendable {
    // MARK: Properties

    let cacheDirectoryURL: URL
    let bundlesDirectoryURL: URL
    let logsDirectoryURL: URL
    let outputsDirectoryURL: URL
    let toolsDirectoryURL: URL
    let skillsDirectoryURL: URL
    let agentSkillLinkURLs: [URL]
    let secretsFileURL: URL
    let lastAgentResponseLogFileURL: URL
    let macOSTargetAppFileURL: URL

    private let dateFormatter = DateFormatter(format: "yyyy.MM.dd")

    // MARK: Computed Properties

    var currentLogFileURL: URL {
        logsDirectoryURL.appendingPathComponent("\(dateFormatter.string(from: Date())).log")
    }

    // MARK: Lifecycle

    init() {
        cacheDirectoryURL = URL.cachesDirectory.appending(path: "Qampanion")
        bundlesDirectoryURL = cacheDirectoryURL.appending(path: "bundles")
        logsDirectoryURL = cacheDirectoryURL.appending(path: "logs")
        outputsDirectoryURL = cacheDirectoryURL.appending(path: "outputs")
        toolsDirectoryURL = URL.applicationSupportDirectory.appending(path: "Qampanion/tools")
        skillsDirectoryURL = URL.homeDirectory.appending(path: ".agents/skills/qampanion")
        agentSkillLinkURLs = [
            URL.homeDirectory.appending(path: ".claude/skills/qampanion"),
            URL.homeDirectory.appending(path: ".codex/skills/qampanion"),
        ]
        secretsFileURL = URL.applicationSupportDirectory.appending(path: "Qampanion/secrets.json")
        lastAgentResponseLogFileURL = logsDirectoryURL.appending(path: "last_agent_response.log")
        macOSTargetAppFileURL = URL.applicationSupportDirectory.appending(path: "Qampanion/macos-target-app.json")
    }
}
