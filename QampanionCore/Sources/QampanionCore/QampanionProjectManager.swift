//
//  QampanionProjectManager.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import Foundation
import Logging

/// Manages project packages on disk.
public protocol QampanionProjectManaging: Actor, Sendable {
    /// Creates a project with the name at the URL.
    func create(_ name: String, at url: URL) async throws(QampanionProjectManagerError) -> Project
    /// Loads the project at the URL.
    func load(at url: URL) async throws(QampanionProjectManagerError) -> Project
    /// Loads the metadata of the project at the URL.
    func loadMetadata(at url: URL) async throws(QampanionProjectManagerError) -> ProjectMetadata
    /// Returns whether a project exists at the URL.
    func projectExists(at url: URL) async -> Bool
    /// Returns the modification date of the project at the URL.
    func projectModificationDate(at url: URL) async -> Date?
    /// Saves the project at the URL and returns the updated project.
    @discardableResult
    func update(_ project: Project, at url: URL) async throws(QampanionProjectManagerError) -> Project
    /// Removes the snapshots that no step of the project uses.
    func removeUnusedSnapshots(of project: Project, at url: URL) async
}

/// Describes errors of the project manager.
public enum QampanionProjectManagerError: ServiceError {
    case projectNotFound
    case projectAlreadyExists
    case projectLoadingFailed(LocalizedError)
    case projectSavingFailed(LocalizedError)

    // MARK: Computed Properties

    public var errorMessage: String {
        switch self {
        case .projectNotFound:
            localized("Project.Error.NotFound")
        case .projectAlreadyExists:
            localized("Project.Error.AlreadyExists")
        case let .projectLoadingFailed(error):
            error.localizedDescription
        case let .projectSavingFailed(error):
            error.localizedDescription
        }
    }

    public var underlyingError: Error? {
        switch self {
        case let .projectLoadingFailed(error), let .projectSavingFailed(error):
            error
        default:
            nil
        }
    }
}

final actor QampanionProjectManager: QampanionProjectManaging {
    // MARK: Properties

    private let recentSnapshotGraceInterval: TimeInterval = 10
    private let projectYAMLCoder: ProjectYAMLCoder = ProjectYAMLCoder()

    private let fileStorageService: FileStorageServicing
    private let logger: Logger = Logger(QampanionProjectManager.self)

    // MARK: Lifecycle

    init(fileStorageService: FileStorageServicing) {
        self.fileStorageService = fileStorageService
    }

    // MARK: Functions

    func create(_ name: String, at url: URL) async throws(QampanionProjectManagerError) -> Project {
        guard await !fileStorageService.exists(at: url) else {
            throw QampanionProjectManagerError.projectAlreadyExists
        }

        let project = Project(
            name: name,
            description: nil,
            parameters: ProjectParameters(environments: []),
            testCases: [:],
            testPlans: [:],
            updatedDate: Date().roundedToMilliseconds,
        )

        try await saveProject(project, to: ProjectPackage(url: url).projectFileURL)
        return project
    }

    func load(at url: URL) async throws(QampanionProjectManagerError) -> Project {
        try await readProject(at: url)
    }

    func loadMetadata(at url: URL) async throws(QampanionProjectManagerError) -> ProjectMetadata {
        try await readProject(at: url)
    }

    func projectExists(at url: URL) async -> Bool {
        await fileStorageService.exists(at: ProjectPackage(url: url).projectFileURL)
    }

    func projectModificationDate(at url: URL) async -> Date? {
        await fileStorageService.latestModificationDate(at: ProjectPackage(url: url).projectFileURL)
    }

    @discardableResult
    func update(_ project: Project, at url: URL) async throws(QampanionProjectManagerError) -> Project {
        let package = ProjectPackage(url: url)

        guard await fileStorageService.exists(at: package.projectFileURL) else {
            throw QampanionProjectManagerError.projectNotFound
        }

        var updatedProject = project
        updatedProject.updatedDate = Date().roundedToMilliseconds

        try await saveProject(updatedProject, to: package.projectFileURL)

        return updatedProject
    }

    func removeUnusedSnapshots(of project: Project, at url: URL) async {
        let package = ProjectPackage(url: url)

        guard await fileStorageService.exists(at: package.snapshotsDirectoryURL) else {
            return
        }

        let testCaseDirectories: [URL]

        do {
            testCaseDirectories = try await fileStorageService.contentsOfDirectory(at: package.snapshotsDirectoryURL)
        } catch {
            logger.error("Failed to clean up unused snapshots: \(error.localizedDescription)")
            return
        }

        for testCaseDirectory in testCaseDirectories {
            do {
                try await removeUnusedSnapshots(in: testCaseDirectory, of: project, package: package)
            } catch {
                logger.error(
                    "Failed to clean up unused snapshots of `\(testCaseDirectory.lastPathComponent)`: \(error.localizedDescription)"
                )
            }
        }
    }
}

// MARK: - Private Methods

private extension QampanionProjectManager {
    func readProject<T: Decodable>(at url: URL) async throws(QampanionProjectManagerError) -> T {
        do {
            let data = try await fileStorageService.readData(from: ProjectPackage(url: url).projectFileURL)
            return try projectYAMLCoder.decode(T.self, from: data)
        } catch FileStorageServiceError.fileNotFound {
            throw QampanionProjectManagerError.projectNotFound
        } catch let error as FileStorageServiceError {
            throw QampanionProjectManagerError.projectLoadingFailed(error)
        } catch let error as ProjectFileError {
            throw QampanionProjectManagerError.projectLoadingFailed(error)
        } catch {
            throw QampanionProjectManagerError.projectLoadingFailed(FileStorageServiceError.internal(error))
        }
    }

    func saveProject(_ project: Project, to fileURL: URL) async throws(QampanionProjectManagerError) {
        do {
            let data = try projectYAMLCoder.encode(project)
            try await fileStorageService.saveData(data, to: fileURL)
        } catch let error as FileStorageServiceError {
            throw QampanionProjectManagerError.projectSavingFailed(error)
        } catch {
            throw QampanionProjectManagerError.projectSavingFailed(FileStorageServiceError.internal(error))
        }
    }

    func removeUnusedSnapshots(
        in testCaseDirectory: URL,
        of project: Project,
        package: ProjectPackage,
    ) async throws(FileStorageServiceError) {
        guard let testCase = project.testCases[testCaseDirectory.lastPathComponent] else {
            if await !isRecentlyModified(testCaseDirectory) {
                await deleteSnapshotItem(at: testCaseDirectory)
            }
            return
        }

        let usedFileNames = Set(
            testCase.steps.compactMap { stepGroup -> String? in
                guard case let .default(step) = stepGroup, step.snapshot != nil else {
                    return nil
                }
                return package.snapshotFileName(stepID: step.id)
            }
        )

        for fileURL in try await fileStorageService.contentsOfDirectory(at: testCaseDirectory)
            where !usedFileNames.contains(fileURL.lastPathComponent) {
            if await !isRecentlyModified(fileURL) {
                await deleteSnapshotItem(at: fileURL)
            }
        }
    }

    func isRecentlyModified(_ url: URL) async -> Bool {
        guard let modificationDate = await fileStorageService.latestModificationDate(at: url) else {
            return true
        }
        return Date().timeIntervalSince(modificationDate) < recentSnapshotGraceInterval
    }

    func deleteSnapshotItem(at url: URL) async {
        do {
            try await fileStorageService.remove(at: url)
        } catch {
            logger.error("Failed to delete unused snapshot `\(url.lastPathComponent)`: \(error.localizedDescription)")
        }
    }
}
