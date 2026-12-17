//
//  LinkedStepDetailsView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct LinkedStepDetailsView: View {
    // MARK: SwiftUI Properties

    @State
    private var state: ViewState<Void> = .loading
    @State
    private var stepViewModel: LinkedStepViewModel?
    @State
    private var testCases: [NameViewModel] = []
    @State
    private var error: Error?

    @Environment(\.sendNotification)
    private var sendNotification: SendNotificationAction

    // MARK: Properties

    let presenter: LinkedStepDetailsPresenting

    // MARK: Content Properties

    var body: some View {
        VStack {
            switch state {
            case .loading:
                ProgressView()
            case let .empty(viewModel):
                EmptyStateView(viewModel)
            case .default:
                if let stepViewModel = Binding($stepViewModel) {
                    contentView(stepViewModel)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task {
            await requestToLoadScreenData()
        }
        .errorAlert(with: $error)
    }
}

// MARK: - Views

private extension LinkedStepDetailsView {
    @ViewBuilder
    func contentView(_ viewModel: Binding<LinkedStepViewModel>) -> some View {
        Form {
            Section("Scene.LinkedStepDetails.ParametersSectionTitle") {
                LabeledContent("Scene.LinkedStepDetails.DescriptionLabel") {
                    TextField("Scene.LinkedStepDetails.DescriptionLabel", text: viewModel.description)
                }

                LabeledContent("Scene.LinkedStepDetails.SelectTestCasePlaceholder") {
                    Picker("Scene.LinkedStepDetails.SelectTestCasePlaceholder", selection: viewModel.linkedTestCase) {
                        Text("Scene.LinkedStepDetails.SelectTestCaseEmptyPlaceholder")
                            .tag(nil as NameViewModel?)

                        ForEach(testCases, id: \.self) { testCase in
                            Text(testCase.name)
                                .tag(testCase as NameViewModel?)
                        }
                    }
                    .labelsHidden()
                }

                LabeledContent("Scene.LinkedStepDetails.RequiredStepLabel") {
                    Toggle("", isOn: viewModel.isRequired)
                }
            }
            .textFieldStyle(.commonInspector())
            .labeledContentStyle(.formHStack)
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .padding(.horizontal, -2)
        .onChangeDebounced(of: viewModel.wrappedValue) { newValue in
            await requestToUpdateParameters(with: newValue)
        }
    }
}

// MARK: - Private Methods

private extension LinkedStepDetailsView {
    func requestToLoadScreenData() async {
        do {
            let viewModel = try await presenter.loadScreenData()
            testCases = viewModel.testCases
            stepViewModel = viewModel.stepDetails
            state = .default(())
        } catch {
            state = .empty(error.emptyViewModel)
        }
    }

    func requestToUpdateParameters(with viewModel: LinkedStepViewModel) async {
        do {
            try await presenter.updateStep(with: viewModel)
            sendNotification(.stepWasUpdated)
        } catch {
            self.error = error
        }
    }
}
