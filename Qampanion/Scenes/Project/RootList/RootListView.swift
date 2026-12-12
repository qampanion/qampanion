//
//  RootListView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct RootListView: View {
    // MARK: SwiftUI Properties

    @State
    private var viewState: ViewState<RootListModels.DefaultStateViewModel> = .loading

    @State
    private var editingTestCaseID: UUID?
    @State
    private var editingTestCaseName: String = ""

    @State
    private var editingTestPlanID: UUID?
    @State
    private var editingTestPlanName: String = ""

    @State
    private var error: Error?
    @State
    private var removeTestCaseConfirmationAlert: RootListItemCellView.ViewModel?
    @State
    private var removeTestPlanConfirmationAlert: RootListItemCellView.ViewModel?

    @FocusState
    private var isFocused: Bool
    @FocusState
    private var isPlanFocused: Bool

    @Environment(\.sendNotification)
    private var sendNotification: SendNotificationAction

    // MARK: Properties

    let presenter: RootListPresenting

    @Binding
    var selectedTestCaseID: UUID?
    @Binding
    var selectedTestPlanID: UUID?

    // MARK: Content Properties

    var body: some View {
        VStack {
            switch viewState {
            case .loading:
                EmptyView()
            case let .empty(viewModel):
                EmptyStateView(viewModel) {
                    AsyncButton("Scene.RootList.AddTestCaseButton", symbol: .create) {
                        await requestToCreateTestCase()
                    }
                    .buttonStyle(.primary(.small))
                }
                .padding()
            case let .default(viewModel):
                contentView(viewModel: viewModel)
            }
        }
        .task {
            await requestToLoadData()
        }
        .onReceive(ActionNotificationType.projectWasReloaded.publisher) { _ in
            await requestToLoadData()
        }
        .onReceive(ActionNotificationType.testExecutionResultWasUpdated.publisher) { _ in
            await requestToLoadData()
        }
        .onReceive(ActionNotificationType.testCaseWasUpdated.publisher) { _ in
            await requestToLoadData()
        }
        .onReceive(ActionNotificationType.testCaseWasDeleted.publisher) { _ in
            await requestToLoadData()
        }
        .onReceive(ActionNotificationType.testPlanWasUpdated.publisher) { _ in
            await requestToLoadData()
        }
        .onReceive(ActionNotificationType.testPlanWasDeleted.publisher) { _ in
            await requestToLoadData()
        }
        .errorAlert(with: $error)
        .confirmationAlert(
            viewModel: $removeTestCaseConfirmationAlert,
            title: "Scene.RootList.DeleteTestCaseConfirmationTitle",
            description: "Scene.RootList.DeleteTestCaseConfirmationDescription",
        ) { viewModel in
            await requestToRemoveTestCase(viewModel)
        }
        .confirmationAlert(
            viewModel: $removeTestPlanConfirmationAlert,
            title: "Scene.RootList.DeleteTestPlanConfirmationTitle",
            description: "Scene.RootList.DeleteTestPlanConfirmationDescription",
        ) { viewModel in
            await requestToRemoveTestPlan(viewModel)
        }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu("Scene.RootList.CreateItemMenuButton", systemImage: SFSymbol.create.name) {
                    AsyncButton("Scene.RootList.AddTestCaseButton", symbol: .rootListItem) {
                        await requestToCreateTestCase()
                    }

                    AsyncButton("Scene.RootList.AddTestPlanButton", symbol: .rootListPlanItem) {
                        await requestToCreateTestPlan()
                    }
                }
                .buttonStyle(.primary())
            }
        }
    }
}

// MARK: - Views

private extension RootListView {
    @ViewBuilder
    func contentView(viewModel: RootListModels.DefaultStateViewModel) -> some View {
        List {
            Section("Scene.RootList.TestCasesSectionTitle") {
                testCasesListView(viewModel.testCases)
            }

            Section("Scene.RootList.TestPlansSectionTitle") {
                testPlansListView(viewModel.testPlans)
            }
        }
        .listStyle(.sidebar)
        .overlay(alignment: .bottomTrailing) {
            sortMenuView(viewModel: viewModel)
        }
    }

    @ViewBuilder
    func sortMenuView(viewModel: RootListModels.DefaultStateViewModel) -> some View {
        Menu {
            ForEach(RootListModels.SortOrder.allCases, id: \.self) { order in
                AsyncButton {
                    await requestToChangeSortOrder(order)
                } label: {
                    if viewModel.sortOrder == order {
                        Label(order.localizedTitle, systemImage: "checkmark")
                    } else {
                        Text(order.localizedTitle)
                    }
                }
            }

            Divider()

            ForEach(RootListModels.SortDirection.allCases, id: \.self) { direction in
                AsyncButton {
                    await requestToChangeSortDirection(direction)
                } label: {
                    if viewModel.sortDirection == direction {
                        Label(direction.localizedTitle, systemImage: "checkmark")
                    } else {
                        Text(direction.localizedTitle)
                    }
                }
            }
        } label: {
            Image(systemName: SFSymbol.sortOrder.name)
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.borderless)
        .padding(12)
    }

    @ViewBuilder
    func testCasesListView(_ testCases: [RootListItemCellView.ViewModel]) -> some View {
        ForEach(testCases, id: \.id) { testCase in
            RootListItemCellView(
                viewModel: testCase,
                selectedItemID: $selectedTestCaseID,
                editingItemID: $editingTestCaseID,
                editingItemName: $editingTestCaseName,
                isFocused: $isFocused,
                onRename: startEditingTestCase(_:),
                onFinishRename: requestToRenameTestCase(_:),
                onDuplicate: requestToDuplicateTestCase(_:),
                onDelete: { _ in
                    removeTestCaseConfirmationAlert = testCase
                },
            )
            .equatable()
            .onMultitapGesture {
                selectedTestPlanID = nil
                selectedTestCaseID = testCase.id
            } onDoubleTap: {
                startEditingTestCase(testCase)
            }
            .tag(testCase.id)
            .listRowInsets(EdgeInsets())
        }
    }

    @ViewBuilder
    func testPlansListView(_ testPlans: [RootListItemCellView.ViewModel]) -> some View {
        ForEach(testPlans, id: \.id) { testPlan in
            RootListItemCellView(
                viewModel: testPlan,
                selectedItemID: $selectedTestPlanID,
                editingItemID: $editingTestPlanID,
                editingItemName: $editingTestPlanName,
                isFocused: $isPlanFocused,
                onRename: startEditingTestPlan(_:),
                onFinishRename: requestToRenameTestPlan(_:),
                onDuplicate: requestToDuplicateTestPlan(_:),
                onDelete: { testPlan in
                    removeTestPlanConfirmationAlert = testPlan
                },
            )
            .equatable()
            .onMultitapGesture {
                selectedTestCaseID = nil
                selectedTestPlanID = testPlan.id
            } onDoubleTap: {
                startEditingTestPlan(testPlan)
            }
            .tag(testPlan.id)
            .listRowInsets(EdgeInsets())
        }
    }
}

// MARK: - Private Methods

private extension RootListView {
    func requestToLoadData() async {
        do {
            viewState = try await presenter.loadData()
        } catch {
            viewState = .empty(error.emptyViewModel)
        }
    }

    func requestToChangeSortOrder(_ order: RootListModels.SortOrder) async {
        await presenter.setSortOrder(order)
        await requestToLoadData()
    }

    func requestToChangeSortDirection(_ direction: RootListModels.SortDirection) async {
        await presenter.setSortDirection(direction)
        await requestToLoadData()
    }

    func requestToCreateTestCase() async {
        do {
            let testCase = try await presenter.createEmptyTestCase()
            await requestToLoadData()
            startEditingTestCase(testCase)
        } catch {
            self.error = error
        }
    }

    func requestToRenameTestCase(_ testCase: RootListItemCellView.ViewModel) async {
        do {
            try await presenter.renameTestCase(with: testCase.id, to: editingTestCaseName)
            await requestToLoadData()
            clearEditingState()
        } catch {
            self.error = error
        }
    }

    func requestToDuplicateTestCase(_ testCase: RootListItemCellView.ViewModel) async {
        do {
            try await presenter.duplicateTestCase(with: testCase.id)
            await requestToLoadData()
        } catch {
            self.error = error
        }
    }

    func requestToRemoveTestCase(_ testCase: RootListItemCellView.ViewModel) async {
        do {
            try await presenter.removeTestCase(with: testCase.id)
            await requestToLoadData()

            if selectedTestCaseID == testCase.id {
                selectedTestCaseID = nil
            }
            sendNotification(.testCaseWasUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToCreateTestPlan() async {
        do {
            let testPlan = try await presenter.createEmptyTestPlan()
            await requestToLoadData()
            startEditingTestPlan(testPlan)
        } catch {
            self.error = error
        }
    }

    func requestToRenameTestPlan(_ testPlan: RootListItemCellView.ViewModel) async {
        do {
            try await presenter.renameTestPlan(with: testPlan.id, to: editingTestPlanName)
            await requestToLoadData()
            clearEditingState()
        } catch {
            self.error = error
        }
    }

    func requestToDuplicateTestPlan(_ testPlan: RootListItemCellView.ViewModel) async {
        do {
            try await presenter.duplicateTestPlan(with: testPlan.id)
            await requestToLoadData()
        } catch {
            self.error = error
        }
    }

    func requestToRemoveTestPlan(_ testPlan: RootListItemCellView.ViewModel) async {
        do {
            try await presenter.removeTestPlan(with: testPlan.id)
            await requestToLoadData()

            if selectedTestPlanID == testPlan.id {
                selectedTestPlanID = nil
            }
        } catch {
            self.error = error
        }
    }

    func startEditingTestCase(_ testCase: RootListItemCellView.ViewModel) {
        editingTestCaseID = testCase.id
        editingTestCaseName = testCase.name
        isFocused = true
    }

    func startEditingTestPlan(_ testPlan: RootListItemCellView.ViewModel) {
        editingTestPlanID = testPlan.id
        editingTestPlanName = testPlan.name
        isPlanFocused = true
    }

    func clearEditingState() {
        editingTestCaseID = nil
        editingTestCaseName = ""
        editingTestPlanID = nil
        editingTestPlanName = ""
        isFocused = false
        isPlanFocused = false
    }
}

// MARK: - Equatable

extension RootListView: @MainActor Equatable {
    static func == (lhs: RootListView, rhs: RootListView) -> Bool {
        lhs.selectedTestCaseID == rhs.selectedTestCaseID && lhs.selectedTestPlanID == rhs.selectedTestPlanID
    }
}
