//
//  TestCaseSettingsView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct TestCaseSettingsView: View {
    // MARK: SwiftUI Properties

    @State
    private var state: ViewState<Void> = .loading
    @State
    private var testCaseViewModel: TestCaseViewModel?
    @State
    private var isShowApplyToAllConfirmationAlert = false
    @State
    private var error: Error?

    @Environment(\.sendNotification)
    private var sendNotification: SendNotificationAction

    // MARK: Properties

    let presenter: TestCaseSettingsPresenting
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
                    if let testCaseViewModel = Binding($testCaseViewModel) {
                        contentView(testCaseViewModel)
                    }
                }
            }
            .frame(minWidth: 300)
            .toolbar {
                ToolbarItem {
                    Spacer()
                }

                ToolbarItem(placement: .cancellationAction) {
                    Button("Scene.TestCaseSettings.CancelButtonTitle", role: .cancel) {
                        onDismiss()
                    }
                    .buttonStyle(.secondary())
                }
                ToolbarItem(placement: .confirmationAction) {
                    AsyncButton("Scene.TestCaseSettings.SaveButtonTitle") {
                        await handleSaveButtonTap()
                    }
                    .buttonStyle(.primary())
                }
            }
        }
        .task {
            await requestToLoadTestCaseDetails()
        }
        .errorAlert(with: $error)
        .alert("Scene.TestCaseSettings.ApplyToAllAlert.Title", isPresented: $isShowApplyToAllConfirmationAlert) {
            AsyncButton("Scene.TestCaseSettings.ApplyToAllAlert.ApplyButton") {
                await requestToApplyDefaultValuesToAllSteps()
                await requestToSaveTestCase()
                onDismiss()
            }

            AsyncButton("Scene.TestCaseSettings.ApplyToAllAlert.SkipButton") {
                await requestToSaveTestCase()
                onDismiss()
            }
        } message: {
            Text("Scene.TestCaseSettings.ApplyToAllAlert.Message")
        }
    }
}

// MARK: - Views

private extension TestCaseSettingsView {
    @ViewBuilder
    func contentView(_ viewModel: Binding<TestCaseViewModel>) -> some View {
        Form {
            Section("Scene.TestCaseSettings.GeneralSectionTitle") {
                LabeledContent("Scene.TestCaseSettings.NameTextFieldPlaceholder") {
                    TextField("Scene.TestCaseSettings.NameTextFieldPlaceholder", text: viewModel.name)
                }

                LabeledContent("Scene.TestCaseSettings.DescriptionTextFieldPlaceholder") {
                    TextField("Scene.TestCaseSettings.DescriptionTextFieldPlaceholder", text: viewModel.description)
                }
            }
            .textFieldStyle(.commonInspector())
            .labeledContentStyle(.formHStack)

            Section("Scene.TestCaseSettings.ParametersSectionTitle") {
                LabeledContent("Scene.TestCaseSettings.ParametersSnapshotTimeIntervalTextFieldPlaceholder") {
                    TextField(
                        "Scene.TestCaseSettings.ParametersSnapshotTimeIntervalTextFieldPlaceholder",
                        value: viewModel.parameters.snapshotsCompareTimeInterval,
                        format: SecondsFormatStyle(),
                    )
                }
            }
            .textFieldStyle(.commonInspector())
            .labeledContentStyle(.formHStack)

            Section("Scene.TestCaseSettings.DefaultValuesSectionTitle") {
                LabeledContent("Scene.TestCaseSettings.DefaultSnapshotThresholdLabel") {
                    TextField(
                        "Scene.TestCaseSettings.DefaultSnapshotThresholdLabel",
                        value: viewModel.defaultValues.snapshotThreshold,
                        format: .number,
                    )
                }
                .textFieldStyle(.commonInspector())
                .labeledContentStyle(.formHStack)

                VStack(alignment: .leading, spacing: 8) {
                    Text("Scene.TestCaseSettings.DefaultExcludedZonesLabel")
                        .font(.body)
                        .foregroundStyle(.textPrimary)

                    if viewModel.defaultValues.excludedZones.isNotEmpty {
                        defaultExcludedZonesView(viewModel)
                    } else {
                        Text("Scene.TestCaseSettings.NoExcludedZonesDescription")
                            .font(.body)
                            .foregroundStyle(.textSecondary)
                            .padding(.vertical, 4)
                    }

                    HStack {
                        Spacer()

                        AsyncButton("Scene.TestCaseSettings.AddExcludedZoneButton", symbol: .create) {
                            await requestToAddExcludedZone()
                        }
                        .buttonStyle(.primaryCompact(.small))
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    func defaultExcludedZonesView(_ viewModel: Binding<TestCaseViewModel>) -> some View {
        VStack(spacing: 6) {
            ForEach(viewModel.defaultValues.excludedZones) { zone in
                ExcludedZoneCellView(
                    viewModel: zone,
                    onChange: { _ in },
                    onMove: { move in
                        await requestToMoveExcludedZone(zoneID: zone.id, to: move)
                    },
                    onConfigure: nil,
                    onDelete: { _ in
                        await requestToRemoveExcludedZone(zoneID: zone.id)
                    },
                )
            }
        }
    }
}

// MARK: - Private Methods

private extension TestCaseSettingsView {
    func requestToLoadTestCaseDetails() async {
        do {
            testCaseViewModel = try await presenter.loadTestCaseDetails()
            state = .default(())
        } catch {
            state = .empty(error.emptyViewModel)
        }
    }

    func handleSaveButtonTap() async {
        guard let testCaseViewModel else {
            await requestToSaveTestCase()
            onDismiss()
            return
        }

        do {
            try await presenter.validateParameters(testCaseViewModel.parameters)

            let isDefaultValuesChanged = try await presenter.isDefaultValuesChanged(
                currentDefaultValues: testCaseViewModel.defaultValues
            )

            if isDefaultValuesChanged {
                isShowApplyToAllConfirmationAlert = true
            } else {
                await requestToSaveTestCase()
                onDismiss()
            }
        } catch {
            self.error = error
        }
    }

    func requestToSaveTestCase() async {
        guard let testCaseViewModel else {
            return
        }

        do {
            try await presenter.saveTestCase(viewModel: testCaseViewModel)
            sendNotification(.testCaseWasUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToApplyDefaultValuesToAllSteps() async {
        guard let testCaseViewModel else { return }

        do {
            try await presenter.applyDefaultValuesToAllSteps(defaultValues: testCaseViewModel.defaultValues)
            sendNotification(.testCaseDefaultValuesWereUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToAddExcludedZone() async {
        guard let testCaseViewModel else { return }

        do {
            let updatedZones = try await presenter.addExcludedZone(to: testCaseViewModel.defaultValues.excludedZones)
            self.testCaseViewModel?.defaultValues.excludedZones = updatedZones
        } catch {
            self.error = error
        }
    }

    func requestToMoveExcludedZone(zoneID: ExcludedZoneViewModel.ID, to moveType: MoveType) async {
        guard let testCaseViewModel else { return }

        do {
            let updatedZones = try await presenter.moveExcludedZone(
                selectedZoneID: zoneID,
                moveType: moveType,
                in: testCaseViewModel.defaultValues.excludedZones,
            )
            self.testCaseViewModel?.defaultValues.excludedZones = updatedZones
        } catch {
            self.error = error
        }
    }

    func requestToRemoveExcludedZone(zoneID: ExcludedZoneViewModel.ID) async {
        guard let testCaseViewModel else { return }

        do {
            let updatedZones = try await presenter.removeExcludedZone(
                selectedZoneID: zoneID,
                from: testCaseViewModel.defaultValues.excludedZones,
            )
            self.testCaseViewModel?.defaultValues.excludedZones = updatedZones
        } catch {
            self.error = error
        }
    }
}
