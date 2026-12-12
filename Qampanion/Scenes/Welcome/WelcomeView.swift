//
//  WelcomeView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct WelcomeView: View {
    // MARK: SwiftUI Properties

    @State
    private var viewState: ViewState<[CachedProjectCellView.ViewModel]> = .loading
    @State
    private var selectedProjectID: UUID?

    @State
    private var isProjectCreatingPresenter: Bool = false
    @State
    private var newProjectName: String = ""
    @State
    private var newProjectURL: URL?

    @State
    private var error: Error?

    @State
    private var isProjectImporting: Bool = false
    @State
    private var isDirectoryPickerPresented: Bool = false

    @Environment(\.openFinder)
    private var openFinder: OpenFinderAction
    @Environment(\.openWindow)
    private var openWindow: OpenWindowAction
    @Environment(\.dismissWindow)
    private var dismissWindow: DismissWindowAction
    @Environment(\.openURL)
    private var openURL: OpenURLAction

    // MARK: Properties

    let presenter: WelcomePresenting
    let completion: @MainActor (URL?) -> Void

    // MARK: Computed Properties

    private var isProjectCreatingAvailable: Bool {
        !newProjectName.isEmpty && newProjectURL != nil
    }

    // MARK: Content Properties

    var body: some View {
        HStack(spacing: 0) {
            previewView

            VStack {
                switch viewState {
                case .loading:
                    EmptyView()
                case let .empty(emptyStateViewModel):
                    EmptyStateView(emptyStateViewModel) {
                        AsyncButton("Scene.Welcome.TryDemoProjectButton") {
                            await requestToOpenDemoProject()
                        }
                        .buttonStyle(.primary(.small))
                    }
                    .padding()
                case let .default(cacheProjects):
                    projectsListView(cacheProjects)
                }
            }
            .frame(maxWidth: 250, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .containerBackground(.regularMaterial, for: .window)
        .ignoresSafeArea()
        .task {
            viewState = await presenter.loadCachedProjects()
            if let updatedViewState = await presenter.validateCachedProjects() {
                viewState = updatedViewState
            }
        }
        .errorAlert(with: $error)
        .fileImporter(
            isPresented: $isProjectImporting,
            allowedContentTypes: [.qampanionDocument],
            allowsMultipleSelection: false,
        ) { result in
            Task {
                await requestToOpenProject(try? result.get().first)
            }
        }
        .sheet(isPresented: $isProjectCreatingPresenter) {
            createProjectView
        }
    }
}

// MARK: - Views

private extension WelcomeView {
    @ViewBuilder
    func projectsListView(_ projects: [CachedProjectCellView.ViewModel]) -> some View {
        List {
            ForEach(projects) { item in
                CachedProjectCellView(viewModel: item, isSelected: item.id == selectedProjectID)
                    .onMultitapGesture {
                        selectedProjectID = item.id
                    } onDoubleTap: {
                        await requestToOpenProject(item.url)
                    }
                    .contextMenu {
                        AsyncButton("Scene.Welcome.ShowProjectFileButton") {
                            openFinder(item.url)
                        }
                        AsyncButton("Scene.Welcome.RemoveProjectButton") {
                            await presenter.removeCachedProject(with: item.id)
                            viewState = await presenter.loadCachedProjects()
                        }
                    }
                    .tag(item.id)
            }
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .padding(.horizontal, -8)
        }
        .listStyle(.inset)
        .scrollIndicators(.hidden)
        .scrollContentBackground(.hidden)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .containerBackground(.thinMaterial, for: .window)
    }

    @ViewBuilder
    var previewView: some View {
        VStack {
            Spacer()
            VStack(spacing: 12) {
                Image(.appIcon)
                    .resizable()
                    .frame(width: 128, height: 128)
                    .clipShape(RoundedRectangle(cornerRadius: 32))
                VStack(spacing: 4) {
                    Text("Common.ProjectName")
                        .font(.title)
                        .foregroundStyle(.textPrimary)
                    Text(Bundle.main.appVersion)
                        .font(.body)
                        .foregroundStyle(.textSecondary)
                }
            }
            Spacer()
            VStack(spacing: 8) {
                AsyncButton("Scene.Welcome.CreateProjectButton", symbol: .welcomeCreateProject) {
                    isProjectCreatingPresenter = true
                }
                .buttonStyle(.primary())
                AsyncButton("Scene.Welcome.OpenProjectButton", symbol: .welcomeOpenProject) {
                    isProjectImporting = true
                }
                .buttonStyle(.primary())

                HStack {
                    AsyncButton("Scene.Welcome.WebsiteButton", symbol: .welcomeNetwork) {
                        openURL(Constants.websiteURL)
                    }
                    .buttonStyle(.secondary())
                    AsyncButton("Scene.Welcome.DocumentationButton", symbol: .welcomeDocumentation) {
                        openURL(Constants.documentationURL)
                    }
                    .buttonStyle(.secondary())
                }
            }
            .frame(maxWidth: 340)
            .padding()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background.darken(by: 0.1))
    }

    @ViewBuilder
    var createProjectView: some View {
        Form {
            LabeledContent("Scene.Welcome.ProjectNameTextFieldPlaceholder") {
                TextField("Scene.Welcome.ProjectNameTextFieldPlaceholder", text: $newProjectName)
            }

            LabeledContent("Scene.Welcome.ProjectDirectoryTextFieldPlaceholder") {
                HStack {
                    Button {
                        isDirectoryPickerPresented = true
                    } label: {
                        Image(systemName: SFSymbol.open.name)
                    }
                    .buttonStyle(.secondaryCompact(.small))
                    Text(newProjectURL?.path() ?? "")
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .formStyle(.grouped)
        .textFieldStyle(.commonInspector())
        .labeledContentStyle(.formHStack)
        .frame(minWidth: 200)
        .toolbar {
            ToolbarItem {
                Spacer()
            }
            ToolbarItem(placement: .cancellationAction) {
                Button("Scene.Welcome.CancelNewProjectButtonTitle", role: .cancel) {
                    isProjectCreatingPresenter = false
                }
                .buttonStyle(.secondary(.small))
            }
            ToolbarItem(placement: .confirmationAction) {
                AsyncButton("Scene.Welcome.SaveNewProjectButtonTitle") {
                    withAnimation(.easeInOut(duration: 0.25)) {
                        isProjectCreatingPresenter = false
                    } completion: {
                        Task {
                            await requestToCreateNewProject(with: newProjectName, at: newProjectURL)
                        }
                    }
                }
                .buttonStyle(.primary(.small))
                .disabled(!isProjectCreatingAvailable)
            }
        }
        .fileImporter(
            isPresented: $isDirectoryPickerPresented,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false,
        ) { result in
            if case let .success(urls) = result {
                newProjectURL = urls.first
            }
        }
    }
}

// MARK: - Private Methods

private extension WelcomeView {
    func requestToOpenProject(_ url: URL?) async {
        do {
            try await presenter.createCachedProject(by: url)
            completion(url)
        } catch {
            self.error = error
        }
    }

    func requestToCreateNewProject(with name: String, at url: URL?) async {
        do {
            let projectURL = try await presenter.createProject(with: name, at: url)
            try await presenter.createCachedProject(by: projectURL)
            completion(projectURL)
        } catch {
            self.error = error
        }
    }

    func requestToOpenDemoProject() async {
        do {
            let url = try await presenter.openDemoProject()
            try await presenter.createCachedProject(by: url)
            completion(url)
        } catch {
            self.error = error
        }
    }
}
