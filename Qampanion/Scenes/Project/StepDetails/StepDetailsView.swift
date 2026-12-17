//
//  StepDetailsView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

struct StepDetailsView: View {
    // MARK: SwiftUI Properties

    @State
    private var state: ViewState<Void> = .loading
    @State
    private var stepViewModel: StepViewModel?
    @State
    private var actions: [ActionViewModel] = []
    @State
    private var excludedZones: [ExcludedZoneViewModel] = []

    @State
    private var popoverAnchor: UUID?
    @State
    private var snapshotVisualEditorSheet: SnapshotVisualEditorModels.ConfigurableItem?
    @State
    private var error: Error?

    @Environment(\.sendNotification)
    private var sendNotification: SendNotificationAction

    // MARK: Properties

    let presenter: StepDetailsPresenting

    let testCaseID: UUID
    let stepID: UUID

    // MARK: Content Properties

    var body: some View {
        VStack {
            switch state {
            case .loading:
                EmptyView()
            case let .empty(viewModel):
                EmptyStateView(viewModel)
            case .default:
                if let stepViewModel = Binding($stepViewModel) {
                    ScrollView {
                        contentView(stepViewModel)
                    }
                    .listRowSeparator(.hidden)
                    .scrollContentBackground(.hidden)
                    .scrollIndicators(.never)
                }
            }
        }
        .backgroundStyle(Color.secondaryBackground)
        .task {
            await requestToLoadData()
        }
        .onReceive(ActionNotificationType.projectWasReloaded.publisher) { _ in
            await requestToLoadData()
        }
        .onReceive(ActionNotificationType.testCaseDefaultValuesWereUpdated.publisher) { _ in
            await requestToLoadData()
        }
        .onReceive(ActionNotificationType.testExecutionResultWasUpdated.publisher) { _ in
            await requestToLoadData()
        }
        .sheet(item: $snapshotVisualEditorSheet) { configurableItem in
            snapshotVisualEditorSheetView(by: configurableItem)
                .frame(width: 280)
        }
        .errorAlert(with: $error)
    }
}

// MARK: - Views

private extension StepDetailsView {
    @ViewBuilder
    func contentView(_ viewModel: Binding<StepViewModel>) -> some View {
        VStack(alignment: .center, spacing: 0) {
            SnapshotFactory.build(
                with: SnapshotFactory.Context(
                    testCaseID: testCaseID,
                    stepID: stepID,
                )
            )
            .padding(.top)
            .padding(.horizontal, 8)

            Form {
                Section("Scene.StepDetails.ParametersSectionTitle") {
                    LabeledContent("Scene.StepDetails.DescriptionLabel") {
                        TextField("Scene.StepDetails.DescriptionLabel", text: viewModel.description)
                    }

                    LabeledContent("Scene.StepDetails.SnapshotThresholdLabel") {
                        TextField(
                            "Scene.StepDetails.SnapshotThresholdLabel", value: viewModel.snapshotThreshold,
                            format: .number,
                        )
                    }

                    LabeledContent("Scene.StepDetails.RequiredStepLabel") {
                        Toggle("", isOn: viewModel.isRequired)
                    }
                }
                .textFieldStyle(.commonInspector())
                .labeledContentStyle(.formHStack)

                Section("Scene.StepDetails.ActionsSectionTitle") {
                    actionsView()

                    AsyncButton("Scene.StepDetails.AddActionButton", symbol: .create) {
                        await requestToCreateEmptyAction()
                    }
                    .buttonStyle(.primary(.small))
                }

                Section("Scene.StepDetails.ExcludedZinesSectionTitle") {
                    excludedZonesView()

                    AsyncButton("Scene.StepDetails.AddExcludedZoneButton", symbol: .create) {
                        await requestToCreateEmptyExcludedZone()
                    }
                    .buttonStyle(.primary(.small))
                }
            }
            .formStyle(.grouped)
            .scrollContentBackground(.hidden)
            .padding(.horizontal, -2)
        }
        .onChangeDebounced(of: viewModel.description.wrappedValue) { newValue in
            await requestToUpdateParameter(type: .description(newValue))
        }
        .onChangeDebounced(of: viewModel.snapshotThreshold.wrappedValue) { newValue in
            await requestToUpdateParameter(type: .snapshotThreshold(newValue))
        }
        .onChangeDebounced(of: viewModel.isRequired.wrappedValue) { newValue in
            await requestToUpdateParameter(type: .requiredExecution(newValue))
        }
    }

    @ViewBuilder
    func actionsView() -> some View {
        VStack(spacing: 6) {
            if actions.isNotEmpty {
                ForEach($actions, id: \.id) { action in
                    ActionCellView(viewModel: action) { type in
                        await requestToUpdateAction(with: action.id, type: type)
                    } onMove: { moveType in
                        await requestToMoveAction(with: action.id, to: moveType)
                    } onConfigure: { action in
                        popoverAnchor = action.id
                        snapshotVisualEditorSheet = .action(action)
                    } onDelete: { action in
                        await requestToRemoveAction(with: action.id)
                    }
                    .id(action.id)
                }
            } else {
                Text("Scene.StepDetails.NoActionsPlaceholder")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, -2)
    }

    @ViewBuilder
    func excludedZonesView() -> some View {
        VStack(spacing: 6) {
            if excludedZones.isNotEmpty {
                ForEach($excludedZones, id: \.id) { zone in
                    ExcludedZoneCellView(viewModel: zone) { viewModel in
                        await requestToUpdateExcludedZone(by: viewModel)
                    } onMove: { moveType in
                        await requestToMoveExcludedZone(with: zone.id, to: moveType)
                    } onConfigure: { zone in
                        popoverAnchor = zone.id
                        snapshotVisualEditorSheet = .excludedZone(zone)
                    } onDelete: { zone in
                        await requestToRemoveExcludedZone(with: zone.id)
                    }
                    .id(zone.id)
                }
            } else {
                Text("Scene.StepDetails.NoExcludedZonesPlaceholder")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, -2)
    }

    @ViewBuilder
    func snapshotVisualEditorSheetView(by configurableItem: SnapshotVisualEditorModels.ConfigurableItem) -> some View {
        SnapshotVisualEditorFactory.build(
            with: SnapshotVisualEditorFactory.Context(
                testCaseID: testCaseID,
                stepID: stepID,
                configurableItem: configurableItem,
                onDataChange: { item in
                    snapshotVisualEditorSheet = nil

                    switch item {
                    case let .action(action):
                        await requestToUpdateAction(with: action.id, type: .action(action.data))
                        await requestToReloadActions()
                    case let .excludedZone(zone):
                        await requestToUpdateExcludedZone(by: zone)
                        await requestToReloadExcludedZones()
                    }
                },
                onCancel: {
                    snapshotVisualEditorSheet = nil
                },
            )
        )
    }
}

// MARK: - Private Methods

private extension StepDetailsView {
    func requestToLoadData() async {
        do {
            stepViewModel = try await presenter.loadStepDetails()
            actions = try await presenter.loadActions()
            excludedZones = try await presenter.loadExcludedZones()
            state = .default(())
        } catch {
            state = .empty(error.emptyViewModel)
        }
    }

    func requestToReloadActions() async {
        do {
            actions = try await presenter.loadActions()
        } catch {
            self.error = error
        }
    }

    func requestToReloadExcludedZones() async {
        do {
            excludedZones = try await presenter.loadExcludedZones()
        } catch {
            self.error = error
        }
    }

    func requestToUpdateParameter(type: StepDetailsModels.UpdateParameterType) async {
        do {
            try await presenter.updateStepParameter(type: type)
            sendNotification(.stepWasUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToCreateEmptyAction() async {
        do {
            try actions.append(await presenter.createEmptyAction())
            sendNotification(.stepWasUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToUpdateAction(with id: UUID, type: ActionCellView.UpdateActionType) async {
        do {
            try await presenter.updateAction(with: id, update: type)
            sendNotification(.stepWasUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToMoveAction(with id: ActionViewModel.ID, to moveType: MoveType) async {
        do {
            try await presenter.moveAction(with: id, to: moveType)
            actions = try await presenter.loadActions()
            sendNotification(.stepWasUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToRemoveAction(with id: UUID) async {
        do {
            try await presenter.removeAction(with: id)
            actions = try await presenter.loadActions()
            sendNotification(.stepWasUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToCreateEmptyExcludedZone() async {
        do {
            try excludedZones.append(await presenter.createEmptyExcludedZone())
            sendNotification(.stepWasUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToUpdateExcludedZone(by viewModel: ExcludedZoneViewModel) async {
        do {
            try await presenter.updateExcludedZone(by: viewModel)
            sendNotification(.stepWasUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToMoveExcludedZone(with id: ExcludedZoneViewModel.ID, to moveType: MoveType) async {
        do {
            try await presenter.moveExcludedZone(with: id, to: moveType)
            excludedZones = try await presenter.loadExcludedZones()
            sendNotification(.stepWasUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToRemoveExcludedZone(with id: UUID) async {
        do {
            try await presenter.removeExcludedZone(with: id)
            excludedZones = try await presenter.loadExcludedZones()
            sendNotification(.stepWasUpdated)
        } catch {
            self.error = error
        }
    }
}

// MARK: - Equtable

extension StepDetailsView: @MainActor Equatable {
    static func == (lhs: StepDetailsView, rhs: StepDetailsView) -> Bool {
        lhs.testCaseID == rhs.testCaseID
            && lhs.stepID == rhs.stepID
    }
}
