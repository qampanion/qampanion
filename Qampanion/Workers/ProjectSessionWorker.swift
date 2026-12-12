//
//  ProjectSessionWorker.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

protocol ProjectSessionWorking: Actor, Sendable {
    func reset() async
}

actor ProjectSessionWorker: ProjectSessionWorking {
    // MARK: Properties

    private let projectProvider: ProjectProviding
    private let logsProvider: LogsProviding
    private let updateProjectWorker: UpdateProjectWorking

    // MARK: Lifecycle

    init(
        projectProvider: ProjectProviding,
        logsProvider: LogsProviding,
        updateProjectWorker: UpdateProjectWorking,
    ) {
        self.projectProvider = projectProvider
        self.logsProvider = logsProvider
        self.updateProjectWorker = updateProjectWorker
    }

    // MARK: Functions

    func reset() async {
        await updateProjectWorker.reset()
        await projectProvider.clearSession()
        await logsProvider.clear()
    }
}
