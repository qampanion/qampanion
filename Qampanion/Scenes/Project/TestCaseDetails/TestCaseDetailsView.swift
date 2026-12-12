//
//  TestCaseDetailsView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct TestCaseDetailsView: View {
    // MARK: SwiftUI Properties

    @State
    private var testCaseState: ViewState<TestCaseViewModel> = .loading
    @State
    private var stepsState: ViewState<[TestCaseDetailsModels.StepCellType]> = .loading
    @State
    private var healthCheck: TestCaseHealthCheckViewModel?
    @State
    private var isSettingsPresented: Bool = false
    @State
    private var error: Error?
    @State
    private var removeTestCaseConfirmationAlert: TestCaseViewModel?
    @State
    private var removeStepConfirmationAlert: TestCaseDetailsModels.StepCellType?
    @State
    private var draggedStepID: UUID?
    @State
    private var dropTargetIndex: Int?

    @Environment(\.sendNotification)
    private var sendNotification: SendNotificationAction

    // MARK: Properties

    let presenter: TestCaseDetailsPresenting
    let testCaseID: UUID

    @Binding
    var selectedStepID: StepSelectionType?

    let isReportAvailable: Bool
    let onDebugLaunch: (UUID) async -> Void
    let onOpenReport: () async -> Void

    // MARK: Content Properties

    var body: some View {
        VStack {
            switch testCaseState {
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
            await requestToLoadData()
        }
        .onReceive(ActionNotificationType.projectWasReloaded.publisher) { _ in
            await requestToLoadData()
        }
        .onReceive(ActionNotificationType.testCaseWasUpdated.publisher) { _ in
            await requestToReloadTestCase()
        }
        .onReceive(ActionNotificationType.stepWasUpdated.publisher) { _ in
            await requestToReloadSteps()
        }
        .onReceive(ActionNotificationType.stepWasDeleted.publisher) { _ in
            await requestToReloadSteps()
        }
        .onReceive(ActionNotificationType.testExecutionResultWasUpdated.publisher) { _ in
            await requestToReloadSteps()
        }
        .sheet(isPresented: $isSettingsPresented) {
            TestCaseSettingsFactory.build(
                with: TestCaseSettingsFactory.Context(
                    testCaseID: testCaseID,
                    onDismiss: {
                        isSettingsPresented = false
                    },
                )
            )
            .frame(maxHeight: 600)
        }
        .errorAlert(with: $error)
        .confirmationAlert(
            viewModel: $removeTestCaseConfirmationAlert,
            title: "Scene.TestCaseDetails.DeleteTestCaseConfirmationTitle",
            description: "Scene.TestCaseDetails.DeleteTestCaseConfirmationDescription",
        ) { _ in
            await requestToRemoveCurrentTestCase()
        }
        .confirmationAlert(
            viewModel: $removeStepConfirmationAlert,
            title: "Scene.TestCaseDetails.DeleteStepConfirmationTitle",
            description: "Scene.TestCaseDetails.DeleteStepConfirmationDescription",
        ) { step in
            await requestToRemoveStep(with: step.id)
        }
    }
}

// MARK: - Views

private extension TestCaseDetailsView {
    func contentView(_ viewModel: TestCaseViewModel) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0, pinnedViews: []) {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        TestCaseHeaderView(
                            name: viewModel.name,
                            description: viewModel.description,
                            healthCheck: healthCheck,
                        )

                        controlButtons(viewModel)
                            .padding(.top, 8)
                            .frame(maxWidth: 480)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                }

                if case let .default(steps) = stepsState {
                    Section {
                        VStack(spacing: 0) {
                            dropZoneView(for: 0)

                            ForEach(Array(steps.enumerated()), id: \.element.id) { index, item in
                                stepCellView(for: item, at: index)

                                dropZoneView(for: index + 1)
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.never)
        .scrollContentBackground(.hidden)
        .overlay(alignment: .center) {
            if case let .empty(viewModel) = stepsState {
                EmptyStateView(viewModel)
                    .padding()
            }
        }
    }

    @ViewBuilder
    func stepCellView(for item: TestCaseDetailsModels.StepCellType, at index: Int) -> some View {
        switch item {
        case let .default(viewModel):
            DefaultStepCellView(
                viewModel: viewModel,
                isSelected: selectedStepID == .default(viewModel.id),
                isStatusPresented: true,
            ) {
                selectedStepID = .default(viewModel.id)
            } onDebug: {
                await onDebugLaunch(viewModel.id)
            } onMove: {
                await requestToMoveStep(with: viewModel.id, to: $0)
            } onDuplicate: {
                await requestToDuplicateStep(with: viewModel.id)
            } onDelete: {
                removeStepConfirmationAlert = item
            }
            .equatable()
            .id(item.id)
            .draggable(viewModel.id.uuidString) {
                DefaultStepCellView(
                    viewModel: viewModel,
                    isSelected: false,
                    isStatusPresented: false,
                    onTap: {},
                    onDebug: {},
                    onMove: { _ in },
                    onDuplicate: {},
                    onDelete: {},
                )
                .equatable()
                .frame(width: 400)
                .opacity(0.8)
            }
        case let .linked(viewModel):
            LinkedStepCellView(
                viewModel: viewModel,
                isSelected: selectedStepID == .linked(viewModel.id),
                isStatusPresented: true,
            ) {
                selectedStepID = .linked(viewModel.id)
            } onDebug: {
                await onDebugLaunch(viewModel.id)
            } onMove: {
                await requestToMoveStep(with: viewModel.id, to: $0)
            } onDuplicate: {
                await requestToDuplicateStep(with: viewModel.id)
            } onDelete: {
                removeStepConfirmationAlert = item
            }
            .equatable()
            .id(item.id)
            .draggable(viewModel.id.uuidString) {
                LinkedStepCellView(
                    viewModel: viewModel,
                    isSelected: false,
                    isStatusPresented: false,
                    onTap: {},
                    onDebug: {},
                    onMove: { _ in },
                    onDuplicate: {},
                    onDelete: {},
                )
                .equatable()
                .frame(width: 400)
                .opacity(0.8)
            }
        case let .networkRequest(viewModel):
            NetworkRequestStepCellView(
                viewModel: viewModel,
                isSelected: selectedStepID == .networkRequest(viewModel.id),
                isStatusPresented: true,
            ) {
                selectedStepID = .networkRequest(viewModel.id)
            } onDebug: {
                await onDebugLaunch(viewModel.id)
            } onMove: {
                await requestToMoveStep(with: viewModel.id, to: $0)
            } onDuplicate: {
                await requestToDuplicateStep(with: viewModel.id)
            } onDelete: {
                removeStepConfirmationAlert = item
            }
            .equatable()
            .id(item.id)
            .draggable(viewModel.id.uuidString) {
                NetworkRequestStepCellView(
                    viewModel: viewModel,
                    isSelected: false,
                    isStatusPresented: false,
                    onTap: {},
                    onDebug: {},
                    onMove: { _ in },
                    onDuplicate: {},
                    onDelete: {},
                )
                .equatable()
                .frame(width: 400)
                .opacity(0.8)
            }
        case let .script(viewModel):
            ScriptStepCellView(
                viewModel: viewModel,
                isSelected: selectedStepID == .script(viewModel.id),
                isStatusPresented: true,
            ) {
                selectedStepID = .script(viewModel.id)
            } onDebug: {
                await onDebugLaunch(viewModel.id)
            } onMove: {
                await requestToMoveStep(with: viewModel.id, to: $0)
            } onDuplicate: {
                await requestToDuplicateStep(with: viewModel.id)
            } onDelete: {
                removeStepConfirmationAlert = item
            }
            .equatable()
            .id(item.id)
            .draggable(viewModel.id.uuidString) {
                ScriptStepCellView(
                    viewModel: viewModel,
                    isSelected: false,
                    isStatusPresented: false,
                    onTap: {},
                    onDebug: {},
                    onMove: { _ in },
                    onDuplicate: {},
                    onDelete: {},
                )
                .equatable()
                .frame(width: 400)
                .opacity(0.8)
            }
        }
    }

    @ViewBuilder
    func dropZoneView(for index: Int) -> some View {
        let isTarget = dropTargetIndex == index

        Rectangle()
            .fill(isTarget ? Color.accentColor : Color.clear)
            .frame(height: 4)
            .frame(maxWidth: .infinity)
            .clipShape(RoundedRectangle(cornerRadius: 5))
            .padding(.leading, 24)
            .padding(.vertical, 2)
            .opacity(0.8)
            .dropDestination(for: String.self) { items, _ in
                guard
                    let draggedIDString = items.first,
                    let draggedID = UUID(uuidString: draggedIDString)
                else {
                    return false
                }

                Task {
                    await requestToMoveStep(with: draggedID, to: index)
                }

                return true
            } isTargeted: { isTargeted in
                dropTargetIndex = isTargeted ? index : nil
            }
    }

    @ViewBuilder
    func controlButtons(_ viewModel: TestCaseViewModel) -> some View {
        HStack {
            Menu("Scene.TestCaseDetails.CreateStepMenuButton", systemImage: SFSymbol.create.name) {
                AsyncButton("Scene.TestCaseDetails.CreateDefaultStepButton") {
                    await requestToCreateDefaultStep()
                }

                AsyncButton("Scene.TestCaseDetails.CreateLinkedStepButton") {
                    await requestToCreateLinkedStep()
                }

                AsyncButton("Scene.TestCaseDetails.CreateNetworkRequestStepButton") {
                    await requestToCreateNetworkRequestStep()
                }

                AsyncButton("Scene.TestCaseDetails.CreateScriptStepButton") {
                    await requestToCreateScriptStep()
                }
            }
            .buttonStyle(.primary())

            AsyncButton("Scene.TestCaseDetails.OpenSettingsButton", symbol: .settings) {
                isSettingsPresented = true
            }
            .buttonStyle(.primary())

            AsyncButton("Scene.TestCaseDetails.OpenReportButton", symbol: .report) {
                await onOpenReport()
            }
            .buttonStyle(.primary())
            .disabled(!isReportAvailable)

            AsyncButton {
                removeTestCaseConfirmationAlert = viewModel
            } label: {
                Image(systemName: SFSymbol.delete.name)
                    .padding(.horizontal, 6)
            }
            .buttonStyle(.destructiveCompact())
        }
    }
}

// MARK: - Private Methods

private extension TestCaseDetailsView {
    func requestToLoadData() async {
        async let testCase = presenter.loadTestCaseDetails()
        async let steps = presenter.loadSteps()
        async let health = presenter.loadHealthChecks()
        testCaseState = await testCase
        stepsState = await steps
        healthCheck = await health
    }

    func requestToReloadTestCase() async {
        async let testCase = presenter.loadTestCaseDetails()
        async let health = presenter.loadHealthChecks()
        testCaseState = await testCase
        healthCheck = await health
    }

    func requestToReloadSteps() async {
        async let steps = presenter.loadSteps()
        async let health = presenter.loadHealthChecks()
        stepsState = await steps
        healthCheck = await health
    }

    func requestToRemoveCurrentTestCase() async {
        do {
            try await presenter.removeCurrentTestCase()
            sendNotification(.testCaseWasDeleted)
        } catch {
            self.error = error
        }
    }

    func requestToCreateDefaultStep() async {
        do {
            try await presenter.createEmptyStep(by: .default)
            stepsState = await presenter.loadSteps()
        } catch {
            self.error = error
        }
    }

    func requestToCreateLinkedStep() async {
        do {
            try await presenter.createEmptyStep(by: .linked)
            stepsState = await presenter.loadSteps()
        } catch {
            self.error = error
        }
    }

    func requestToCreateNetworkRequestStep() async {
        do {
            try await presenter.createEmptyStep(by: .networkRequest)
            stepsState = await presenter.loadSteps()
        } catch {
            self.error = error
        }
    }

    func requestToCreateScriptStep() async {
        do {
            try await presenter.createEmptyStep(by: .script)
            stepsState = await presenter.loadSteps()
        } catch {
            self.error = error
        }
    }

    func requestToMoveStep(with id: DefaultStepCellView.ViewModel.ID, to moveType: MoveType) async {
        do {
            try await presenter.moveStep(with: id, to: moveType)
            stepsState = await presenter.loadSteps()
        } catch {
            self.error = error
        }
    }

    func requestToMoveStep(with draggedID: UUID, to dropIndex: Int) async {
        do {
            try await presenter.moveStep(with: draggedID, to: dropIndex)
            stepsState = await presenter.loadSteps()
        } catch {
            self.error = error
        }
    }

    func requestToDuplicateStep(with id: DefaultStepCellView.ViewModel.ID) async {
        do {
            try await presenter.duplicateStep(with: id)
            stepsState = await presenter.loadSteps()
        } catch {
            self.error = error
        }
    }

    func requestToRemoveStep(with id: DefaultStepCellView.ViewModel.ID) async {
        do {
            try await presenter.removeStep(with: id)
            stepsState = await presenter.loadSteps()
            selectedStepID = nil
        } catch {
            self.error = error
        }
    }
}

// MARK: - Equtable

extension TestCaseDetailsView: @MainActor Equatable {
    static func == (lhs: TestCaseDetailsView, rhs: TestCaseDetailsView) -> Bool {
        lhs.testCaseID == rhs.testCaseID
            && lhs.selectedStepID == rhs.selectedStepID
            && lhs.isReportAvailable == rhs.isReportAvailable
    }
}
