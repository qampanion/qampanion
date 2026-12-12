//
//  NetworkRequestStepDetailsView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct NetworkRequestStepDetailsView: View {
    // MARK: SwiftUI Properties

    @State
    private var state: ViewState<Void> = .loading
    @State
    private var stepViewModel: NetworkRequestStepViewModel?
    @State
    private var responseParameters: [ResponseComparisonViewModel] = []
    @State
    private var environmentKeys: [String] = []
    @State
    private var statusCodeText: String = ""
    @State
    private var error: Error?

    @Environment(\.sendNotification)
    private var sendNotification: SendNotificationAction

    // MARK: Properties

    let presenter: NetworkRequestStepDetailsPresenting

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

private extension NetworkRequestStepDetailsView {
    @ViewBuilder
    func contentView(_ viewModel: Binding<NetworkRequestStepViewModel>) -> some View {
        Form {
            Section("Scene.NetworkRequestStepDetails.ParametersSectionTitle") {
                LabeledContent("Scene.NetworkRequestStepDetails.DescriptionLabel") {
                    TextField("Scene.NetworkRequestStepDetails.DescriptionLabel", text: viewModel.description)
                }
                .labeledContentStyle(.formHStack)

                LabeledContent("Scene.NetworkRequestStepDetails.RequiredStepLabel") {
                    Toggle("", isOn: viewModel.isRequired)
                }
                .labeledContentStyle(.formHStack)
            }
            .textFieldStyle(.commonInspector())
            .labeledContentStyle(.formHStack)

            Section("Scene.NetworkRequestStepDetails.RequestSectionTitle") {
                LabeledContent("Scene.NetworkRequestStepDetails.MethodLabel") {
                    Picker("Scene.NetworkRequestStepDetails.MethodLabel", selection: viewModel.method) {
                        ForEach(NetworkRequestMethod.allCases, id: \.self) { method in
                            Text(method.description).tag(method)
                        }
                    }
                    .labelsHidden()
                }
                .labeledContentStyle(.formHStack)

                LabeledContent("Scene.NetworkRequestStepDetails.UrlLabel") {
                    TextField("Scene.NetworkRequestStepDetails.UrlLabel", text: viewModel.url)
                }
                .labeledContentStyle(.formHStack)

                LabeledContent("Scene.NetworkRequestStepDetails.ExpectedStatusCodeLabel") {
                    TextField(
                        "Scene.NetworkRequestStepDetails.ExpectedStatusCodeLabel",
                        text: $statusCodeText,
                    )
                    .onChange(of: statusCodeText) { _, newValue in
                        if let code = Int(newValue) {
                            viewModel.expectedStatusCode.wrappedValue = code
                        }
                    }
                }

                LabeledContent("Scene.NetworkRequestStepDetails.HeadersLabel") {
                    PlainTextEditor(text: viewModel.headers)
                        .textEditorStyle()
                        .frame(minHeight: 80)
                }
                .labeledContentStyle(.formVStack)

                LabeledContent("Scene.NetworkRequestStepDetails.BodyLabel") {
                    PlainTextEditor(text: viewModel.body)
                        .textEditorStyle()
                        .frame(minHeight: 80)
                }
                .labeledContentStyle(.formVStack)
            }
            .textFieldStyle(.commonInspector())

            Section("Scene.NetworkRequestStepDetails.ExpectedValuesSectionTitle") {
                responseParametersView()

                AsyncButton("Scene.NetworkRequestStepDetails.AddResponseParameterButton", symbol: .create) {
                    await requestToCreateEmptyResponseParameter()
                }
                .buttonStyle(.primary(.small))
            }
            .textFieldStyle(.commonInspector())
            .labeledContentStyle(.formHStack)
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

    @ViewBuilder
    func responseParametersView() -> some View {
        VStack(spacing: 6) {
            if responseParameters.isEmpty {
                Text("Scene.NetworkRequestStepDetails.NoResponseParametersPlaceholder")
                    .font(.body)
                    .foregroundStyle(.secondary)
            } else {
                ForEach($responseParameters, id: \.id) { parameter in
                    ResponseComparisonCellView(
                        viewModel: parameter,
                        environmentKeys: environmentKeys,
                    ) { viewModel in
                        await requestToUpdateResponseParameter(by: viewModel)
                    } onMove: { moveType in
                        await requestToMoveResponseParameter(with: parameter.id, to: moveType)
                    } onDelete: { viewModel in
                        await requestToRemoveResponseParameter(with: viewModel.id)
                    }
                    .id(parameter.id)
                }
            }
        }
        .padding(.vertical, -2)
    }
}

// MARK: - Private Methods

private extension NetworkRequestStepDetailsView {
    func requestToLoadScreenData() async {
        do {
            let viewModel = try await presenter.loadScreenData()
            stepViewModel = viewModel.stepDetails
            responseParameters = viewModel.responseParameters
            environmentKeys = viewModel.environmentKeys
            statusCodeText = "\(viewModel.stepDetails.expectedStatusCode)"
            state = .default(())
        } catch {
            state = .empty(error.emptyViewModel)
        }
    }

    func requestToUpdateParameters(with viewModel: NetworkRequestStepViewModel) async {
        do {
            try await presenter.updateStep(with: viewModel)
            sendNotification(.stepWasUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToCreateEmptyResponseParameter() async {
        do {
            let viewModel = try await presenter.createEmptyResponseParameter()
            responseParameters.append(viewModel)
            sendNotification(.stepWasUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToUpdateResponseParameter(by viewModel: ResponseComparisonViewModel) async {
        do {
            try await presenter.updateResponseParameter(by: viewModel)
            sendNotification(.stepWasUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToMoveResponseParameter(with id: ResponseComparisonViewModel.ID, to moveType: MoveType) async {
        do {
            try await presenter.moveResponseParameter(with: id, to: moveType)
            let screenData = try await presenter.loadScreenData()
            responseParameters = screenData.responseParameters
            sendNotification(.stepWasUpdated)
        } catch {
            self.error = error
        }
    }

    func requestToRemoveResponseParameter(with id: ResponseComparisonViewModel.ID) async {
        do {
            try await presenter.removeResponseParameter(with: id)
            responseParameters.removeAll { $0.id == id }
            sendNotification(.stepWasUpdated)
        } catch {
            self.error = error
        }
    }
}
