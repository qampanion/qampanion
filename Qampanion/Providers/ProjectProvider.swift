//
//  ProjectProvider.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import QampanionCore

protocol ProjectProviding: Actor, Sendable {
    var activeProject: Project { get async throws(QampanionDataStoreError) }
    var activeProjectURL: URL { get async throws(QampanionDataStoreError) }
    var activeDevice: Device { get async throws(QampanionDataStoreError) }

    func setActiveProject(_ project: Project, url: URL) async
    func setActiveProjectUpdatedDate(_ date: Date) async throws(QampanionDataStoreError)
    func setActiveDevice(_ device: Device?) async
    func setActiveBundle(_ bundle: AppBundle?) async
    func clearSession() async
}

final actor ProjectProvider: ProjectProviding {
    // MARK: Properties

    private let dataStore: QampanionDataStoring
    private let projectManger: QampanionProjectManaging

    // MARK: Computed Properties

    var activeProject: Project {
        get async throws(QampanionDataStoreError) {
            try await dataStore.activeProject
        }
    }

    var activeProjectURL: URL {
        get async throws(QampanionDataStoreError) {
            try await dataStore.activeProjectURL
        }
    }

    var activeDevice: Device {
        get async throws(QampanionDataStoreError) {
            try await dataStore.activeDevice
        }
    }

    var activeBundle: AppBundle {
        get async throws(QampanionDataStoreError) {
            try await dataStore.activeBundle
        }
    }

    // MARK: Lifecycle

    init(dataStore: QampanionDataStoring, projectManger: QampanionProjectManaging) {
        self.dataStore = dataStore
        self.projectManger = projectManger
    }

    // MARK: Functions

    func setActiveProject(_ project: Project, url: URL) async {
        await dataStore.setActiveProject(project, url: url)
    }

    func setActiveProjectUpdatedDate(_ date: Date) async throws(QampanionDataStoreError) {
        try await dataStore.setActiveProjectUpdatedDate(date)
    }

    func setActiveDevice(_ device: Device?) async {
        await dataStore.setActiveDevice(device)
    }

    func setActiveBundle(_ bundle: AppBundle?) async {
        await dataStore.setActiveBundle(bundle)
    }

    func clearSession() async {
        await dataStore.clear()
    }
}
