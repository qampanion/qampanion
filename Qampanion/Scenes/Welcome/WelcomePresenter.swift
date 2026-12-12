//
//  WelcomePresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

protocol WelcomePresenting: Actor, Sendable {
    func loadCachedProjects() -> ViewState<[CachedProjectCellView.ViewModel]>
    func validateCachedProjects() async -> ViewState<[CachedProjectCellView.ViewModel]>?
    func removeCachedProject(with id: UUID)
    func createProject(with name: String, at folderURL: URL?) async throws -> URL
    func createCachedProject(by url: URL?) async throws
    func openDemoProject() async throws -> URL
}

actor WelcomePresenter: WelcomePresenting {
    // MARK: Properties

    private let coreProjectManager: QampanionProjectManaging
    private let analyticsService: AnalyticsServicing
    private let demoProjectManager: QampanionDemoProjectManaging
    private let encoder: JSONEncoder

    @StorageWrapper
    private var recentProjects: Set<RecentProject>

    // MARK: Computed Properties

    private var emptyStateViewModel: EmptyStateViewModel {
        EmptyStateViewModel.empty(
            with: "Scene.Welcome.EmptyState.Title",
            description: "Scene.Welcome.EmptyState.Description",
            icon: .image(.emptyStateProjects, size: 56),
        )
    }

    // MARK: Lifecycle

    init(
        coreProjectManager: QampanionProjectManaging,
        analyticsService: AnalyticsServicing,
        demoProjectManager: QampanionDemoProjectManaging,
        encoder: JSONEncoder,
        recentProjects: StorageWrapper<Set<RecentProject>>,
    ) {
        self.coreProjectManager = coreProjectManager
        self.analyticsService = analyticsService
        self.demoProjectManager = demoProjectManager
        self.encoder = encoder
        _recentProjects = recentProjects
    }

    // MARK: Functions

    func loadCachedProjects() -> ViewState<[CachedProjectCellView.ViewModel]> {
        makeProjectsViewState(from: recentProjects)
    }

    func validateCachedProjects() async -> ViewState<[CachedProjectCellView.ViewModel]>? {
        let existingProjects = recentProjects

        for project in existingProjects where await !coreProjectManager.projectExists(at: project.url) {
            recentProjects.remove(project)
        }

        guard recentProjects != existingProjects else {
            return nil
        }
        return makeProjectsViewState(from: recentProjects)
    }

    func removeCachedProject(with id: UUID) {
        guard let project = recentProjects.first(where: { $0.id == id }) else {
            return
        }
        recentProjects.remove(project)
    }

    func createProject(with name: String, at folderURL: URL?) async throws -> URL {
        guard let folderURL else {
            throw WelcomeError.projectURLNotSpecified
        }

        let projectURL = folderURL.appendingPathComponent(name).appendingPathExtension("qpn")
        _ = try await coreProjectManager.create(name, at: projectURL)

        analyticsService.track(
            eventName: .projectCreated,
            additionals: ["projects_count": "\(recentProjects.count)"],
        )

        return projectURL
    }

    func createCachedProject(by url: URL?) async throws {
        guard let url else {
            throw WelcomeError.projectURLNotSpecified
        }

        let project = try await coreProjectManager.loadMetadata(at: url)
        let recentProject = RecentProject(
            id: project.id,
            title: project.name,
            url: url,
            createdAt: Date(),
        )

        recentProjects.insert(recentProject)
    }

    func openDemoProject() async throws -> URL {
        try await demoProjectManager.createDemoProject()
    }

    private func makeProjectsViewState(from projects: Set<RecentProject>) -> ViewState<
        [CachedProjectCellView.ViewModel]
    > {
        let sortedProjects = projects.sorted {
            $0.createdAt < $1.createdAt
        }

        let viewModels = sortedProjects.map {
            CachedProjectCellView.ViewModel(
                id: $0.id,
                icon: .image(.welcomeProjectIcon, size: 24),
                title: $0.title,
                url: $0.url,
            )
        }
        return sortedProjects.isNotEmpty ? .default(viewModels) : .empty(emptyStateViewModel)
    }
}
