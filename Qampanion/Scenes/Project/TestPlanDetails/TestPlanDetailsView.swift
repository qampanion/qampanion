//
//  TestPlanDetailsView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct TestPlanDetailsView: View {
    // MARK: SwiftUI Properties

    @State
    private var testPlanState: ViewState<TestPlanViewModel> = .loading
    @State
    private var testCasesState: ViewState<[PlannedTestCaseCellView.ViewModel]> = .loading
    @State
    private var isSettingsPresented: Bool = false
    @State
    private var error: Error?
    @State
    private var removeTestPlanConfirmationAlert: TestPlanViewModel?

    @Environment(\.sendNotification)
    private var sendNotification: SendNotificationAction

    // MARK: Properties

    let testPlanID: UUID
    let isReportAvailable: Bool
    let onOpenReport: () async -> Void
    let presenter: TestPlanDetailsPresenting

    // MARK: Content Properties

    var body: some View {
        VStack {
            switch testPlanState {
            case .loading:
                ProgressView()
            case let .empty(viewModel):
                EmptyStateView(viewModel)
            case let .default(viewModel):
                contentView(viewModel)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .backgroundStyle(Color.background)
        .task {
            await requestToFetchData()
        }
        .onReceive(ActionNotificationType.projectWasReloaded.publisher) { _ in
            await requestToFetchData()
        }
        .onReceive(ActionNotificationType.testPlanWasUpdated.publisher) { _ in
            await requestToFetchData()
        }
        .onReceive(ActionNotificationType.testExecutionResultWasUpdated.publisher) { _ in
            await requestToReloadTestCases()
        }
        .sheet(isPresented: $isSettingsPresented) {
            TestPlanSettingsFactory.build(
                with: TestPlanSettingsFactory.Context(
                    testPlanID: testPlanID,
                    onDismiss: {
                        isSettingsPresented = false
                    },
                )
            )
            .frame(maxHeight: 600)
        }
        .errorAlert(with: $error)
        .confirmationAlert(
            viewModel: $removeTestPlanConfirmationAlert,
            title: "Scene.TestPlanDetails.DeleteTestPlanConfirmationTitle",
            description: "Scene.TestPlanDetails.DeleteTestPlanConfirmationDescription",
        ) { _ in
            await requestToRemoveCurrentTestPlan()
        }
    }
}

// MARK: - Views

private extension TestPlanDetailsView {
    func contentView(_ viewModel: TestPlanViewModel) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: []) {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(viewModel.name)
                            .font(.title)

                        if viewModel.description.isNotEmpty {
                            Text(viewModel.description)
                                .font(.body)
                                .foregroundColor(.secondary)
                                .padding(.top, -4)
                        }

                        controlButtons(viewModel)
                            .frame(maxWidth: 340)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                }

                if case let .default(testCases) = testCasesState {
                    Section {
                        ForEach(testCases, id: \.id) { testCase in
                            PlannedTestCaseCellView(
                                viewModel: testCase,
                                isSelected: testCase.isSelected,
                            ) { isSelected in
                                await requestToChangeSelectionState(testCaseID: testCase.id, isSelected: isSelected)
                            }
                            .equatable()
                            .padding(.bottom, 8)
                            .tag(testCase.id)
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.never)
        .overlay(alignment: .center) {
            if case let .empty(viewModel) = testCasesState {
                EmptyStateView(viewModel)
                    .padding()
            }
        }
    }

    @ViewBuilder
    func controlButtons(_ viewModel: TestPlanViewModel) -> some View {
        HStack {
            AsyncButton("Scene.TestPlanDetails.OpenSettingsButton", symbol: .settings) {
                isSettingsPresented = true
            }
            .buttonStyle(.primary())

            AsyncButton("Scene.TestPlanDetails.OpenReportButton", symbol: .report) {
                await onOpenReport()
            }
            .buttonStyle(.primary())
            .disabled(!isReportAvailable)

            AsyncButton {
                removeTestPlanConfirmationAlert = viewModel
            } label: {
                Image(systemName: SFSymbol.delete.name)
                    .padding(.horizontal, 6)
            }
            .buttonStyle(.destructiveCompact())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: - Private Methods

private extension TestPlanDetailsView {
    func requestToFetchData() async {
        testPlanState = await presenter.fetchData()
        testCasesState = await presenter.loadTestCases()
    }

    func requestToReloadTestCases() async {
        testCasesState = await presenter.loadTestCases()
    }

    func requestToChangeSelectionState(testCaseID: UUID, isSelected: Bool) async {
        do {
            try await presenter.changeSelectionState(testCaseID: testCaseID, isSelected: isSelected)
            testCasesState = await presenter.loadTestCases()
        } catch {
            self.error = error
        }
    }

    func requestToRemoveCurrentTestPlan() async {
        do {
            try await presenter.removeCurrentTestPlan()
            sendNotification(.testPlanWasDeleted)
        } catch {
            self.error = error
        }
    }
}
