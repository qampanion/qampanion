//
//  ProjectSettingsView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct ProjectSettingsView: View {
    // MARK: SwiftUI Properties

    @State
    private var state: ViewState<Void> = .loading
    @State
    private var projectViewModel: ProjectViewModel?

    @State
    private var error: Error?

    @Environment(\.sendNotification)
    private var sendNotification: SendNotificationAction

    // MARK: Properties

    let presenter: ProjectSettingsPresenting
    let onDismiss: () -> Void

    // MARK: Content Properties

    var body: some View {
        VStack {
            if let projectViewModel = Binding($projectViewModel) {
                contentView(projectViewModel)
                    .toolbar {
                        ToolbarItem {
                            Spacer()
                        }
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Scene.ProjectSettings.CloseButtonTitle", role: .cancel) {
                                onDismiss()
                            }
                            .buttonStyle(.secondary())
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            AsyncButton("Scene.ProjectSettings.SaveButtonTitle") {
                                await requestToSaveProject()
                                onDismiss()
                            }
                            .buttonStyle(.primary())
                        }
                    }
            }
        }
        .task {
            await requestToLoadProjectDetails()
        }
        .errorAlert(with: $error)
    }
}

// MARK: - Views

private extension ProjectSettingsView {
    @ViewBuilder
    func contentView(_ viewModel: Binding<ProjectViewModel>) -> some View {
        Form {
            Section("Scene.ProjectSettings.GeneralSectionTitle") {
                LabeledContent("Scene.ProjectSettings.NameTextFieldPlaceholder") {
                    TextField("Scene.ProjectSettings.NameTextFieldPlaceholder", text: viewModel.name)
                }

                LabeledContent("Scene.ProjectSettings.DescriptionTextFieldPlaceholder") {
                    TextField("Scene.ProjectSettings.DescriptionTextFieldPlaceholder", text: viewModel.description)
                }
            }

            Section("Scene.ProjectSettings.EnvironmentsSectionTitle") {
                environmentsView(viewModel.parameters.environments)
            }

            Section("Scene.ProjectSettings.AISectionTitle") {
                aiView(viewModel.parameters)
            }
        }
        .formStyle(.grouped)
        .textFieldStyle(.commonInspector())
        .labeledContentStyle(.formHStack)
    }

    @ViewBuilder
    func aiView(_ parameters: Binding<ProjectParametersViewModel>) -> some View {
        LabeledContent("Scene.ProjectSettings.AIBaseURLLabel") {
            TextField(
                "Scene.ProjectSettings.AIBaseURLLabel", text: parameters.aiBaseURL,
                prompt: Text(verbatim: "https://api.openai.com/v1"),
            )
        }

        LabeledContent("Scene.ProjectSettings.AITokenLabel") {
            SecureField("Scene.ProjectSettings.AITokenLabel", text: parameters.aiToken)
        }

        LabeledContent("Scene.ProjectSettings.AIModelLabel") {
            TextField("Scene.ProjectSettings.AIModelLabel", text: parameters.aiModel, prompt: Text(verbatim: "gpt-4o"))
        }

        LabeledContent("Scene.ProjectSettings.SelfHealingEnabledLabel") {
            Toggle("", isOn: parameters.isSelfHealingEnabled)
        }

        LabeledContent("Scene.ProjectSettings.SelfHealingPromptLabel") {
            PlainTextEditor(text: parameters.selfHealingPrompt)
                .textEditorStyle()
                .frame(minHeight: 80)
        }
        .labeledContentStyle(.formVStack)

        LabeledContent("Scene.ProjectSettings.SelfHealingMaxCallsPerTestCaseLabel") {
            TextField(
                "Scene.ProjectSettings.SelfHealingMaxCallsPerTestCaseLabel",
                value: parameters.selfHealingMaxCallsPerTestCase,
                format: .number,
            )
        }

        LabeledContent("Scene.ProjectSettings.SelfHealingMaxCallsPerStepLabel") {
            TextField(
                "Scene.ProjectSettings.SelfHealingMaxCallsPerStepLabel",
                value: parameters.selfHealingMaxCallsPerStep,
                format: .number,
            )
        }

        Text("Scene.ProjectSettings.AIPrivacyNote")
            .font(.callout)
            .foregroundStyle(.textSecondary)
    }

    @ViewBuilder
    func environmentsView(_ environments: Binding<[EnvironmentViewModel]>) -> some View {
        if environments.isNotEmpty {
            ForEach(environments, id: \.id) { $environment in
                EnvironmentCellView(viewModel: $environment) {
                    environments.wrappedValue.removeAll { $0.id == environment.id }
                }
            }
        } else {
            EmptyStateView(
                .empty(
                    with: "Scene.ProjectSettings.EmptyState.NoEnvironmentsTitle",
                    description: "Scene.ProjectSettings.EmptyState.NoEnvironmentsDescription",
                    icon: .symbol(.projectSettingsEnvironmentsEmpty, size: 32),
                )
            )
        }

        HStack {
            Spacer()

            AsyncButton("Scene.ProjectSettings.AddNewEnvironmentButtonTitle", symbol: .create) {
                environments.wrappedValue.append(EnvironmentViewModel())
            }
            .buttonStyle(.primaryCompact())
        }
    }
}

// MARK: - Private Methods

private extension ProjectSettingsView {
    func requestToLoadProjectDetails() async {
        do {
            state = .loading
            projectViewModel = try await presenter.loadProjectDetails()
            state = .default(())
        } catch {
            state = .empty(error.emptyViewModel)
        }
    }

    func requestToSaveProject() async {
        guard let projectViewModel else {
            return
        }

        do {
            try await presenter.saveProject(viewModel: projectViewModel)
            sendNotification(.projectWasUpdated)
        } catch {
            self.error = error
        }
    }
}
