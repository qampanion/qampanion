//
//  ScriptStepDetailsView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct ScriptStepDetailsView: View {
    // MARK: SwiftUI Properties

    @State
    private var state: ViewState<Void> = .loading
    @State
    private var stepViewModel: ScriptStepViewModel?
    @State
    private var error: Error?

    @Environment(\.sendNotification)
    private var sendNotification: SendNotificationAction

    // MARK: Properties

    let presenter: ScriptStepDetailsPresenting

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
        .backgroundStyle(Color.secondaryBackground)
        .task {
            await requestToLoadScreenData()
        }
        .errorAlert(with: $error)
    }
}

// MARK: - Views

private extension ScriptStepDetailsView {
    @ViewBuilder
    func contentView(_ viewModel: Binding<ScriptStepViewModel>) -> some View {
        Form {
            Section("Scene.ScriptStepDetails.ParametersSectionTitle") {
                LabeledContent("Scene.ScriptStepDetails.DescriptionLabel") {
                    TextField("Scene.ScriptStepDetails.DescriptionLabel", text: viewModel.description)
                }
                .labeledContentStyle(.formHStack)

                LabeledContent("Scene.ScriptStepDetails.RequiredStepLabel") {
                    Toggle("", isOn: viewModel.isRequired)
                }
                .labeledContentStyle(.formHStack)
            }
            .textFieldStyle(.commonInspector())
            .labeledContentStyle(.formHStack)

            Section("Scene.ScriptStepDetails.ScriptSectionTitle") {
                PlainTextEditor(text: viewModel.script)
                    .textEditorStyle()
                    .frame(minHeight: 200)
            }
            .textFieldStyle(.commonInspector())
        }
        .formStyle(.grouped)
        .listRowSeparator(.hidden)
        .scrollContentBackground(.hidden)
        .scrollIndicators(.never)
        .padding(.horizontal, -2)
        .onChangeDebounced(of: viewModel.wrappedValue) { newValue in
            await requestToUpdateParameters(with: newValue)
        }
    }
}

// MARK: - Private Methods

private extension ScriptStepDetailsView {
    func requestToLoadScreenData() async {
        do {
            let viewModel = try await presenter.loadScreenData()
            stepViewModel = viewModel.stepDetails
            state = .default(())
        } catch {
            state = .empty(error.emptyViewModel)
        }
    }

    func requestToUpdateParameters(with viewModel: ScriptStepViewModel) async {
        do {
            try await presenter.updateStep(with: viewModel)
            sendNotification(.stepWasUpdated)
        } catch {
            self.error = error
        }
    }
}
