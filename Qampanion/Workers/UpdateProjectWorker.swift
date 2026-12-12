//
//  UpdateProjectWorker.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import OSLog
import QampanionCore

protocol UpdateProjectWorking: Actor, Sendable {
    func performProjectUpdate() async -> AsyncThrowingStream<UpdateProjectResult, Error>
    func performForcedProjectUpdate() async throws
    func performProjectReload() async throws
    func reset() async
}

actor UpdateProjectWorker: UpdateProjectWorking {
    // MARK: Properties

    private let projectProvider: ProjectProviding
    private let coreProjectManager: QampanionProjectManaging
    private let logsProvider: LogsProviding
    private let logger = Logger(subsystem: "QampanionApp", category: "UpdateProjectWorker")

    private var lastSavedProjectHash: Int?
    private var lastSeenModificationDate: Date?
    private var updateLoopTask: Task<Void, Never>?

    // MARK: Lifecycle

    init(
        projectProvider: ProjectProviding,
        coreProjectManager: QampanionProjectManaging,
        logsProvider: LogsProviding,
    ) {
        self.projectProvider = projectProvider
        self.coreProjectManager = coreProjectManager
        self.logsProvider = logsProvider
    }

    // MARK: Functions

    func performProjectUpdate() async -> AsyncThrowingStream<UpdateProjectResult, Error> {
        let (stream, continuation) = AsyncThrowingStream<UpdateProjectResult, Error>.makeStream()
        let previousTask = updateLoopTask

        if let previousTask {
            logger.debug("Cancelling previous update loop")
            previousTask.cancel()
        }

        let loopTask = Task(priority: .utility) {
            await previousTask?.value
            await runUpdateLoop(continuation: continuation)
        }

        updateLoopTask = loopTask
        continuation.onTermination = { _ in
            loopTask.cancel()
        }

        return stream
    }

    func performForcedProjectUpdate() async throws {
        logger.debug("Force project update started")

        let project = try await projectProvider.activeProject
        let projectURL = try await projectProvider.activeProjectURL
        let updatedProject = try await coreProjectManager.update(project, at: projectURL)
        await coreProjectManager.removeUnusedSnapshots(of: updatedProject, at: projectURL)

        try await projectProvider.setActiveProjectUpdatedDate(updatedProject.updatedDate)

        lastSavedProjectHash = updatedProject.hashValue
        lastSeenModificationDate = nil

        logger.debug("Force project update completed")
    }

    func performProjectReload() async throws {
        logger.debug("Project reload started")

        let projectURL = try await projectProvider.activeProjectURL
        let reloadedProject = try await coreProjectManager.load(at: projectURL)

        await projectProvider.setActiveProject(reloadedProject, url: projectURL)

        lastSavedProjectHash = reloadedProject.hashValue
        lastSeenModificationDate = nil

        logger.debug("Project reload completed")
    }

    func reset() async {
        let task = updateLoopTask

        task?.cancel()
        await task?.value

        guard updateLoopTask == task else { return }

        updateLoopTask = nil
        lastSavedProjectHash = nil
        lastSeenModificationDate = nil

        logger.debug("Worker state reset")
    }
}

// MARK: - Private Methods

private extension UpdateProjectWorker {
    func runUpdateLoop(continuation: AsyncThrowingStream<UpdateProjectResult, Error>.Continuation) async {
        logger.debug("Update loop started")

        while !Task.isCancelled {
            do {
                let project = try await projectProvider.activeProject
                let projectURL = try await projectProvider.activeProjectURL
                let modificationDate = await coreProjectManager.projectModificationDate(at: projectURL)
                let currentHash = project.hashValue
                let hasLocalChanges = lastSavedProjectHash.map { $0 != currentHash } ?? false
                let sourceProject: ProjectMetadata?

                if modificationDate == nil || modificationDate != lastSeenModificationDate {
                    do {
                        sourceProject = try await coreProjectManager.loadMetadata(at: projectURL)
                    } catch QampanionProjectManagerError.projectLoadingFailed where hasLocalChanges {
                        logger.debug("Project conflict reason=unreadableFileWithLocalEdits")

                        continuation.yield(.conflict)
                        try await Task.sleep(for: .seconds(2))
                        continue
                    }
                } else {
                    sourceProject = nil
                }

                if lastSavedProjectHash == nil {
                    lastSavedProjectHash = currentHash
                }

                if let sourceProject, project.updatedDate != sourceProject.updatedDate {
                    if lastSavedProjectHash == currentHash {
                        let reloadedProject = try await coreProjectManager.load(at: projectURL)

                        let latestProject = try await projectProvider.activeProject
                        guard latestProject.hashValue == currentHash else {
                            logger.debug("Project conflict reason=localEditDuringReload")

                            continuation.yield(.conflict)
                            try await Task.sleep(for: .seconds(2))
                            continue
                        }

                        await projectProvider.setActiveProject(reloadedProject, url: projectURL)
                        lastSavedProjectHash = reloadedProject.hashValue
                        lastSeenModificationDate = nil

                        logger.debug("Project reloaded from disk")

                        continuation.yield(.reloaded)
                    } else {
                        logger.debug("Project conflict reason=externalChangeWithLocalEdits")

                        continuation.yield(.conflict)
                    }
                } else if let lastHash = lastSavedProjectHash, lastHash != currentHash {
                    logger.debug("Project update started")

                    let updatedProject = try await coreProjectManager.update(project, at: projectURL)
                    await coreProjectManager.removeUnusedSnapshots(of: updatedProject, at: projectURL)

                    try await projectProvider.setActiveProjectUpdatedDate(updatedProject.updatedDate)
                    lastSavedProjectHash = updatedProject.hashValue
                    lastSeenModificationDate = nil

                    continuation.yield(.updated)

                    logger.debug("Project update completed")
                } else {
                    lastSeenModificationDate = modificationDate
                }

                try await Task.sleep(for: .seconds(2))
            } catch {
                if Task.isCancelled || error is CancellationError {
                    break
                }

                let errorType = String(describing: type(of: error))

                logger.debug("Project update failed with error type: \(errorType, privacy: .public)")
                await logsProvider.push(
                    .error,
                    message: "Common.Error.ProjectUpdateFailed_\(error.localizedDescription)",
                )

                do {
                    try await Task.sleep(for: .seconds(5))
                } catch {
                    break
                }
            }
        }

        let reason = Task.isCancelled ? "cancelled" : "finished"
        logger.debug("Update loop stopped, reason: \(reason, privacy: .public)")

        continuation.finish()
    }
}
