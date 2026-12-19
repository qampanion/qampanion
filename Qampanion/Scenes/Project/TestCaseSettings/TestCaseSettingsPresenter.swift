//
//  TestCaseSettingsPresenter.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 09.12.2026.
//

import QampanionCore
import SwiftUI

protocol TestCaseSettingsPresenting: Actor, Sendable {
    func loadTestCaseDetails() async throws(TestCaseSettingsError) -> TestCaseViewModel
    func validateParameters(_ parameters: TestCaseParametersViewModel) throws(TestCaseSettingsError)
    func saveTestCase(viewModel: TestCaseViewModel) async throws
    func applyDefaultValuesToAllSteps(defaultValues: TestCaseDefaultValuesViewModel) async throws
    func addExcludedZone(to currentZones: [ExcludedZoneViewModel]) async throws -> [ExcludedZoneViewModel]
    func removeExcludedZone(selectedZoneID: ExcludedZoneViewModel.ID, from currentZones: [ExcludedZoneViewModel])
        async throws -> [ExcludedZoneViewModel]
    func moveExcludedZone(
        selectedZoneID: ExcludedZoneViewModel.ID,
        moveType: MoveType,
        in currentZones: [ExcludedZoneViewModel],
    ) async throws -> [ExcludedZoneViewModel]
    func isDefaultValuesChanged(currentDefaultValues: TestCaseDefaultValuesViewModel) async throws -> Bool
}

actor TestCaseSettingsPresenter: TestCaseSettingsPresenting {
    // MARK: Properties

    private let testCaseID: UUID
    private let projectProvider: ProjectProviding
    private let testCaseProvider: TestCaseProviding

    // MARK: Lifecycle

    init(testCaseID: UUID, projectProvider: ProjectProviding, testCaseProvider: TestCaseProviding) {
        self.testCaseID = testCaseID
        self.projectProvider = projectProvider
        self.testCaseProvider = testCaseProvider
    }

    // MARK: Functions

    func loadTestCaseDetails() async throws(TestCaseSettingsError) -> TestCaseViewModel {
        do {
            let testCase = try await testCaseProvider.loadTestCase(by: testCaseID)

            let viewModel = TestCaseViewModel(
                id: testCase.id,
                name: testCase.name,
                description: testCase.description ?? "",
                parameters: TestCaseParametersViewModel(
                    snapshotsCompareTimeInterval: testCase.parameters.snapshotsCompareTimeInterval
                ),
                defaultValues: getTestCaseDefaultValuesViewModel(from: testCase),
            )

            return viewModel
        } catch {
            throw TestCaseSettingsError.testCaseLoadingFailed(error)
        }
    }

    func validateParameters(_ parameters: TestCaseParametersViewModel) throws(TestCaseSettingsError) {
        do throws(ActionDurationError) {
            _ = try ActionDuration(seconds: parameters.snapshotsCompareTimeInterval)
        } catch {
            throw .invalidSnapshotInterval(error)
        }
    }

    func saveTestCase(viewModel: TestCaseViewModel) async throws {
        try validateParameters(viewModel.parameters)

        var testCase = try await testCaseProvider.loadTestCase(by: testCaseID)

        testCase.name = viewModel.name
        testCase.description = viewModel.description
        testCase.parameters.snapshotsCompareTimeInterval = viewModel.parameters.snapshotsCompareTimeInterval
        testCase.defaultValues.snapshotThreshold = viewModel.defaultValues.snapshotThreshold
        testCase.defaultValues.excludedZones = viewModel.defaultValues.excludedZones.map {
            ExcludedZone(
                id: $0.id,
                description: $0.description,
                position: $0.position,
                size: $0.size,
                isEnabled: $0.isEnabled,
                type: .global,
            )
        }

        try await testCaseProvider.update(testCase)
    }

    func applyDefaultValuesToAllSteps(defaultValues: TestCaseDefaultValuesViewModel) async throws {
        var testCase = try await testCaseProvider.loadTestCase(by: testCaseID)

        let oldZones = testCase.defaultValues.excludedZones
        let newZones = defaultValues.excludedZones.map {
            ExcludedZone(
                id: $0.id,
                description: $0.description,
                position: $0.position,
                size: $0.size,
                isEnabled: $0.isEnabled,
                type: .global,
            )
        }

        testCase.steps = testCase.steps.map { stepGroup in
            switch stepGroup {
            case var .default(step):
                step.parameters.snapshotCompareThreshold = defaultValues.snapshotThreshold

                var updatedZones = step.excludedZones

                let oldZoneIDs = Set(oldZones.map { $0.id })
                let newZoneIDs = Set(newZones.map { $0.id })
                let zonesToRemove = oldZoneIDs.subtracting(newZoneIDs)

                updatedZones.removeAll { zonesToRemove.contains($0.id) }

                for newZone in newZones {
                    if let index = updatedZones.firstIndex(where: { $0.id == newZone.id }) {
                        let isZoneEnabled = updatedZones[index].isEnabled
                        var updatedZone = newZone
                        updatedZone.isEnabled = isZoneEnabled
                        updatedZones[index] = updatedZone
                    } else {
                        updatedZones.append(newZone)
                    }
                }

                step.excludedZones = updatedZones
                return .default(step)
            case .linkedSteps:
                return stepGroup
            case .networkRequest:
                return stepGroup
            case .script:
                return stepGroup
            }
        }

        try await testCaseProvider.update(testCase)
    }

    func addExcludedZone(to currentZones: [ExcludedZoneViewModel]) async throws -> [ExcludedZoneViewModel] {
        let newZone = ExcludedZoneViewModel(
            id: UUID(),
            description: String(localized: "Scene.TestCaseSettings.AddExcludedZoneButton.NewZone"),
            positionX: 0,
            positionY: 0,
            sizeWidth: 0,
            sizeHeight: 0,
            isEnabled: true,
        )

        var updatedZones = currentZones
        updatedZones.append(newZone)

        return updatedZones
    }

    func moveExcludedZone(
        selectedZoneID: ExcludedZoneViewModel.ID,
        moveType: MoveType,
        in currentZones: [ExcludedZoneViewModel],
    ) async throws -> [ExcludedZoneViewModel] {
        var excludedZones = currentZones

        guard let currentIndex = excludedZones.firstIndex(where: { $0.id == selectedZoneID }) else {
            return excludedZones
        }

        switch moveType {
        case .up:
            guard currentIndex > 0 else { return excludedZones }
            excludedZones.swapAt(currentIndex, currentIndex - 1)
        case .down:
            guard currentIndex < excludedZones.count - 1 else { return excludedZones }
            excludedZones.swapAt(currentIndex, currentIndex + 1)
        }

        return excludedZones
    }

    func removeExcludedZone(selectedZoneID: ExcludedZoneViewModel.ID, from currentZones: [ExcludedZoneViewModel])
        async throws -> [ExcludedZoneViewModel] {
        var updatedZones = currentZones

        if let index = updatedZones.firstIndex(where: { $0.id == selectedZoneID }) {
            updatedZones.remove(at: index)
        }

        return updatedZones
    }

    func isDefaultValuesChanged(currentDefaultValues: TestCaseDefaultValuesViewModel) async throws -> Bool {
        let testCase = try await testCaseProvider.loadTestCase(by: testCaseID)

        guard testCase.steps.isNotEmpty else { return false }

        let originalDefaultValues = TestCaseDefaultValuesViewModel(
            snapshotThreshold: testCase.defaultValues.snapshotThreshold,
            excludedZones: testCase.defaultValues.excludedZones.map { zone in
                ExcludedZoneViewModel(from: zone)
            },
        )

        return currentDefaultValues != originalDefaultValues
    }
}

private extension TestCaseSettingsPresenter {
    func getTestCaseDefaultValuesViewModel(from testCase: TestCase) -> TestCaseDefaultValuesViewModel {
        TestCaseDefaultValuesViewModel(
            snapshotThreshold: testCase.defaultValues.snapshotThreshold,
            excludedZones: testCase.defaultValues.excludedZones.map { zone in
                ExcludedZoneViewModel(from: zone)
            },
        )
    }
}
