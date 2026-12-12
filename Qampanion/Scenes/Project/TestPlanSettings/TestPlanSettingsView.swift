//
//  TestPlanSettingsView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct TestPlanSettingsView: View {
    // MARK: SwiftUI Properties

    @State
    private var state: ViewState<Void> = .loading
    @State
    private var testPlanViewModel: TestPlanViewModel?
    @State
    private var error: Error?

    @Environment(\.sendNotification)
    private var sendNotification: SendNotificationAction

    // MARK: Properties

    let presenter: TestPlanSettingsPresenting
    let onDismiss: () -> Void

    // MARK: Content Properties

    var body: some View {
        NavigationStack {
            VStack {
                switch state {
                case .loading:
                    EmptyView()
                case let .empty(viewModel):
                    EmptyStateView(viewModel)
                case .default:
                    if let testPlanViewModel = Binding($testPlanViewModel) {
                        contentView(testPlanViewModel)
                    }
                }
            }
            .frame(minWidth: 300)
            .toolbar {
                ToolbarItem {
                    Spacer()
                }

                ToolbarItem(placement: .cancellationAction) {
                    Button("Scene.TestPlanSettings.CancelButtonTitle", role: .cancel) {
                        onDismiss()
                    }
                    .buttonStyle(.secondary())
                }
                ToolbarItem(placement: .confirmationAction) {
                    AsyncButton("Scene.TestPlanSettings.SaveButtonTitle") {
                        await handleSaveButtonTap()
                    }
                    .buttonStyle(.primary())
                }
            }
        }
        .task {
            await requestToLoadTestPlanDetails()
        }
        .errorAlert(with: $error)
    }
}

// MARK: - Views

private extension TestPlanSettingsView {
    @ViewBuilder
    func contentView(_ viewModel: Binding<TestPlanViewModel>) -> some View {
        Form {
            Section("Scene.TestPlanSettings.GeneralSectionTitle") {
                LabeledContent("Scene.TestPlanSettings.NameTextFieldPlaceholder") {
                    TextField("Scene.TestPlanSettings.NameTextFieldPlaceholder", text: viewModel.name)
                }

                LabeledContent("Scene.TestPlanSettings.DescriptionTextFieldPlaceholder") {
                    TextField("Scene.TestPlanSettings.DescriptionTextFieldPlaceholder", text: viewModel.description)
                }
            }
            .textFieldStyle(.commonInspector())
            .labeledContentStyle(.formHStack)
        }
        .formStyle(.grouped)
    }
}

// MARK: - Private Methods

private extension TestPlanSettingsView {
    func requestToLoadTestPlanDetails() async {
        do {
            testPlanViewModel = try await presenter.loadTestPlanDetails()
            state = .default(())
        } catch {
            state = .empty(error.emptyViewModel)
        }
    }

    func handleSaveButtonTap() async {
        await requestToSaveTestPlan()
        onDismiss()
    }

    func requestToSaveTestPlan() async {
        guard let testPlanViewModel else {
            return
        }

        do {
            try await presenter.saveTestPlan(viewModel: testPlanViewModel)
            sendNotification(.testPlanWasUpdated)
        } catch {
            self.error = error
        }
    }
}
