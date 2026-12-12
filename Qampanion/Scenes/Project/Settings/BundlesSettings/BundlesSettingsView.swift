//
//  BundlesSettingsView.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import SwiftUI

struct BundlesSettingsView: View {
    // MARK: SwiftUI Properties

    @State
    private var state: ViewState<[BundlesSettingsModels.BundleItemViewModel]> = .loading
    @State
    private var isAppImporterPresented: Bool = false
    @State
    private var isDownloading: Bool = false

    @State
    private var name: String = ""
    @State
    private var sourceType: BundleSourceType = .local

    @State
    private var sourceURL: URL? = nil
    @State
    private var sourcePath: String = ""

    @State
    private var error: Error?
    @State
    private var removeBundleConfirmationAlert: BundlesSettingsModels.BundleItemViewModel?

    @Environment(\.sendNotification)
    private var sendNotification: SendNotificationAction

    // MARK: Properties

    let presenter: BundlesSettingsPresenting
    let onDismiss: () -> Void

    // MARK: Content Properties

    var body: some View {
        Form {
            Section("Scene.BundlesSettings.ImportSection") {
                importSectionView()
                    .textFieldStyle(.commonInspector())
                    .labeledContentStyle(.formHStack)
                    .disabled(isDownloading)
            }

            Section("Scene.BundlesSettings.BundlesSection") {
                bundlesListView()
            }
        }
        .formStyle(.grouped)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task {
            await requestToFetchData()
        }
        .toolbar {
            ToolbarItem {
                Spacer()
            }
            ToolbarItem(placement: .cancellationAction) {
                Button("Scene.BundlesSettings.CloseButtonTitle", role: .cancel) {
                    onDismiss()
                }
                .buttonStyle(.secondary())
            }
        }
        .onChange(of: sourceType) { _, _ in
            sourceURL = nil
            sourcePath = ""
        }
        .fileImporter(
            isPresented: $isAppImporterPresented,
            allowedContentTypes: [.application, .androidApplication, .zip],
            allowsMultipleSelection: false,
        ) { result in
            if case let .success(urls) = result {
                sourceURL = urls.first
                sourcePath = sourceURL?.path() ?? ""
            }
        }
        .errorAlert(with: $error)
        .confirmationAlert(
            viewModel: $removeBundleConfirmationAlert,
            title: "Scene.BundlesSettings.DeleteBundleConfirmationTitle",
            description: "Scene.BundlesSettings.DeleteBundleConfirmationDescription",
        ) { bundle in
            await requestToRemoveBundle(id: bundle.id)
        }
    }
}

// MARK: - Views

private extension BundlesSettingsView {
    @ViewBuilder
    func importSectionView() -> some View {
        LabeledContent("Scene.BundlesSettings.NamePlaceholder") {
            TextField("Scene.BundlesSettings.NamePlaceholder", text: $name)
        }

        switch sourceType {
        case .local:
            LabeledContent("Scene.BundlesSettings.BundleFilePathPlaceholder") {
                HStack(spacing: 8) {
                    TextField("Scene.BundlesSettings.BundleFilePathPlaceholder", text: $sourcePath)
                        .textFieldStyle(.common())

                    Button {
                        isAppImporterPresented = true
                    } label: {
                        Image(systemName: SFSymbol.projectSettingsSelectFile.name)
                            .font(.footnote)
                            .padding(.horizontal, 6)
                    }
                    .buttonStyle(.primaryCompact())
                }
            }
        case .network:
            LabeledContent("Scene.BundlesSettings.EnterLinkPlaceholder") {
                TextField("Scene.BundlesSettings.EnterLinkPlaceholder", text: $sourcePath)
            }
        }

        HStack {
            Picker("Common.Empty", selection: $sourceType) {
                ForEach(BundleSourceType.allCases) { type in
                    Text(type.localizedName)
                        .tag(type)
                }
            }
            .pickerStyle(.segmented)
            .controlSize(.regular)
            .labelsHidden()

            Spacer()

            AsyncButton("Scene.BundlesSettings.ImportNewBuildButton", symbol: .projectSettingsImportApp) {
                await requestToImportBuild()
            }
            .buttonStyle(.primaryCompact())
        }
    }

    @ViewBuilder
    func bundlesListView() -> some View {
        switch state {
        case .loading:
            HStack {
                ProgressView()
                    .scaleEffect(0.65)
            }
            .frame(maxWidth: .infinity)
            .padding(4)
        case let .empty(viewModel):
            EmptyStateView(viewModel)
                .frame(minHeight: 120)
        case let .default(bundles):
            List {
                ForEach(bundles, id: \.id) { bundle in
                    HStack(spacing: 12) {
                        HStack(spacing: 6) {
                            Image(systemName: bundle.icon.name)
                                .foregroundStyle(.textSecondary)

                            VStack(alignment: .leading, spacing: 2) {
                                Text(bundle.name)
                                Text(bundle.details)
                                    .font(.caption)
                                    .foregroundStyle(.textSecondary)
                            }
                        }

                        Spacer()

                        AsyncButton {
                            removeBundleConfirmationAlert = bundle
                        } label: {
                            Image(systemName: SFSymbol.delete.name)
                                .font(.callout)
                                .foregroundStyle(.textSecondary)
                        }
                        .buttonStyle(.secondaryCompact())
                    }
                    .font(.body)
                    .foregroundStyle(.textPrimary)
                    .frame(minHeight: 26)
                }
            }
        }
    }
}

// MARK: - Private Methods

private extension BundlesSettingsView {
    func requestToFetchData() async {
        state = await presenter.fetchData()
    }

    func requestToImportBuild() async {
        isDownloading = true

        do {
            switch sourceType {
            case .local:
                try await presenter.importBundle(with: name, source: .localFile(sourceURL))
            case .network:
                try await presenter.importBundle(with: name, source: .link(sourcePath))
            }

            await requestToFetchData()
            resetInputFields()
            sendNotification(.devicesWereUpdated)
        } catch {
            self.error = error
        }

        isDownloading = false
    }

    func requestToRemoveBundle(id: UUID) async {
        do {
            try await presenter.removeBundle(withID: id)
            await requestToFetchData()

            sendNotification(.devicesWereUpdated)
        } catch {
            self.error = error
        }
    }

    func resetInputFields() {
        name = ""
        sourceURL = nil
        sourcePath = ""
        sourceType = .local
    }
}
