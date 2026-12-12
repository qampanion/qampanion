//
//  QampanionProjectManagerTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 11.12.2026.
//

import Foundation
import Mockable
@testable import QampanionCore
import Testing

@Suite("QampanionProjectManager")
struct QampanionProjectManagerTests {
    @Test("Should create and save a project when the project does not exist")
    func createSavesNewProjectWhenProjectDoesNotExist() async throws {
        // given
        let (sut, fileStorageService) = makeSUT()
        let packageURL = makePackageURL()
        let package = ProjectPackage(url: packageURL)
        given(fileStorageService).exists(at: .value(packageURL)).willReturn(false)
        given(fileStorageService).saveData(.any, to: .value(package.projectFileURL)).willReturn()

        // when
        let project = try await sut.create("My Project", at: packageURL)

        // then
        #expect(project.name == "My Project")
        #expect(project.testCases.isEmpty)
        verify(fileStorageService).saveData(.any, to: .value(package.projectFileURL)).called(.once)
    }

    @Test("Should throw projectAlreadyExists when the project already exists")
    func createThrowsAlreadyExistsWhenProjectExists() async throws {
        // given
        let (sut, fileStorageService) = makeSUT()
        let packageURL = makePackageURL()
        given(fileStorageService).exists(at: .value(packageURL)).willReturn(true)

        // when
        await #expect {
            try await sut.create("My Project", at: packageURL)
        } throws: { error in
            guard case .projectAlreadyExists = error as? QampanionProjectManagerError else {
                return false
            }
            return true
        }

        // then
        verify(fileStorageService).saveData(.any, to: .any).called(.never)
    }

    @Test("Should round-trip a created project through real file storage")
    func createAndLoadRoundTripsProjectUsingRealFileStorage() async throws {
        // given
        let temporaryDirectory = try TemporaryDirectory()
        defer { temporaryDirectory.remove() }
        let sut = QampanionProjectManager(fileStorageService: FileStorageService())
        let packageURL = temporaryDirectory.url.appending(path: "RoundTrip.qpn", directoryHint: .isDirectory)

        // when
        let created = try await sut.create("Round Trip Project", at: packageURL)
        let loaded = try await sut.load(at: packageURL)

        // then
        #expect(loaded.id == created.id)
        #expect(loaded.name == "Round Trip Project")
        #expect(loaded.updatedDate == created.updatedDate)
    }

    @Test("Should throw projectNotFound when loading a missing project")
    func loadThrowsNotFoundWhenProjectFileMissing() async throws {
        // given
        let (sut, fileStorageService) = makeSUT()
        let packageURL = makePackageURL()
        let package = ProjectPackage(url: packageURL)
        given(fileStorageService).readData(from: .value(package.projectFileURL)).willThrow(
            FileStorageServiceError.fileNotFound
        )

        // when
        await #expect {
            try await sut.load(at: packageURL)
        } throws: { error in
            guard case .projectNotFound = error as? QampanionProjectManagerError else {
                return false
            }
            return true
        }
    }

    @Test("Should throw projectLoadingFailed when reading the project fails")
    func loadThrowsLoadingFailedWhenFileStorageFails() async throws {
        // given
        let (sut, fileStorageService) = makeSUT()
        let packageURL = makePackageURL()
        let package = ProjectPackage(url: packageURL)
        given(fileStorageService).readData(from: .value(package.projectFileURL)).willThrow(
            FileStorageServiceError.permissionDenied
        )

        // when
        await #expect {
            try await sut.load(at: packageURL)
        } throws: { error in
            guard case .projectLoadingFailed(let underlying) = error as? QampanionProjectManagerError,
                  let storageError = underlying as? FileStorageServiceError,
                  case .permissionDenied = storageError
            else {
                return false
            }
            return true
        }
    }

    @Test("Should return the project metadata when the project file exists")
    func loadMetadataReturnsProjectMetadata() async throws {
        // given
        let (sut, fileStorageService) = makeSUT()
        let packageURL = makePackageURL()
        let package = ProjectPackage(url: packageURL)
        let project = makeProject(name: "Metadata Project")
        let yamlData = try ProjectYAMLCoder().encode(project)
        given(fileStorageService).readData(from: .value(package.projectFileURL)).willReturn(yamlData)

        // when
        let metadata = try await sut.loadMetadata(at: packageURL)

        // then
        #expect(metadata.id == project.id)
        #expect(metadata.name == project.name)
        #expect(metadata.description == project.description)
        #expect(metadata.updatedDate == project.updatedDate)
    }

    @Test("Should return whether the project file exists")
    func projectExistsReturnsStorageExistence() async {
        // given
        let (sut, fileStorageService) = makeSUT()
        let packageURL = makePackageURL()
        let package = ProjectPackage(url: packageURL)
        given(fileStorageService).exists(at: .value(package.projectFileURL)).willReturn(true)

        // when
        let exists = await sut.projectExists(at: packageURL)

        // then
        #expect(exists)
        verify(fileStorageService).exists(at: .value(package.projectFileURL)).called(.once)
    }

    @Test("Should return the project modification date when the project file exists")
    func projectModificationDateReturnsLatestModificationDate() async {
        // given
        let (sut, fileStorageService) = makeSUT()
        let packageURL = makePackageURL()
        let package = ProjectPackage(url: packageURL)
        let expectedDate = Date(timeIntervalSince1970: 1_700_000_000)
        given(fileStorageService).latestModificationDate(at: .value(package.projectFileURL)).willReturn(expectedDate)

        // when
        let date = await sut.projectModificationDate(at: packageURL)

        // then
        #expect(date == expectedDate)
    }

    @Test("Should refresh the modification date and save the project when updating")
    func updateRefreshesDateAndSavesProject() async throws {
        // given
        let (sut, fileStorageService) = makeSUT()
        let packageURL = makePackageURL()
        let package = ProjectPackage(url: packageURL)
        var project = makeProject(name: "Updated Project")
        project.updatedDate = Date(timeIntervalSince1970: 1_600_000_000)
        given(fileStorageService).exists(at: .value(package.projectFileURL)).willReturn(true)
        given(fileStorageService).saveData(.any, to: .value(package.projectFileURL)).willReturn()

        // when
        let updated = try await sut.update(project, at: packageURL)

        // then
        #expect(updated.id == project.id)
        #expect(updated.name == "Updated Project")
        #expect(updated.updatedDate > project.updatedDate)
        verify(fileStorageService).saveData(.any, to: .value(package.projectFileURL)).called(.once)
    }

    @Test("Should throw projectNotFound when updating a missing project")
    func updateThrowsNotFoundWhenProjectMissing() async throws {
        // given
        let (sut, fileStorageService) = makeSUT()
        let packageURL = makePackageURL()
        let package = ProjectPackage(url: packageURL)
        let project = makeProject(name: "Updated Project")
        given(fileStorageService).exists(at: .value(package.projectFileURL)).willReturn(false)

        // when
        await #expect {
            try await sut.update(project, at: packageURL)
        } throws: { error in
            guard case .projectNotFound = error as? QampanionProjectManagerError else {
                return false
            }
            return true
        }

        // then
        verify(fileStorageService).saveData(.any, to: .any).called(.never)
    }

    @Test("Should throw projectSavingFailed when saving the project fails")
    func updateThrowsSavingFailedWhenWriteFails() async throws {
        // given
        let (sut, fileStorageService) = makeSUT()
        let packageURL = makePackageURL()
        let package = ProjectPackage(url: packageURL)
        let project = makeProject(name: "Updated Project")
        given(fileStorageService).exists(at: .value(package.projectFileURL)).willReturn(true)
        given(fileStorageService).saveData(.any, to: .value(package.projectFileURL)).willThrow(
            FileStorageServiceError.permissionDenied
        )

        // when
        await #expect {
            try await sut.update(project, at: packageURL)
        } throws: { error in
            guard case .projectSavingFailed(let underlying) = error as? QampanionProjectManagerError,
                  let storageError = underlying as? FileStorageServiceError,
                  case .permissionDenied = storageError
            else {
                return false
            }
            return true
        }
    }

    @Test("Should remove only unreferenced snapshots and stale test-case folders")
    func removeUnusedSnapshotsDeletesOnlyUnreferencedAndStaleItems() async {
        // given
        let (sut, fileStorageService) = makeSUT()
        let packageURL = makePackageURL()
        let package = ProjectPackage(url: packageURL)
        let usedStep = makeStep(id: Step.ID(), hasSnapshot: true)
        let testCase = makeTestCase(id: TestCase.ID(), steps: [.default(usedStep)])
        let project = makeProject(name: "Snapshots Project", testCases: [testCase])

        let usedCaseDir = package.snapshotsDirectoryURL(testCaseID: testCase.id)
        let deletedCaseDir = package.snapshotsDirectoryURL(testCaseID: TestCase.ID())
        let recentCaseDir = package.snapshotsDirectoryURL(testCaseID: TestCase.ID())
        let usedSnapshotURL = package.snapshotURL(testCaseID: testCase.id, stepID: usedStep.id)
        let unusedSnapshotURL = package.snapshotURL(testCaseID: testCase.id, stepID: Step.ID())
        let recentSnapshotURL = package.snapshotURL(testCaseID: testCase.id, stepID: Step.ID())
        let oldDate = Date().addingTimeInterval(-3600)
        let recentDate = Date()

        given(fileStorageService).exists(at: .value(package.snapshotsDirectoryURL)).willReturn(true)
        given(fileStorageService).contentsOfDirectory(at: .value(package.snapshotsDirectoryURL)).willReturn(
            [usedCaseDir, deletedCaseDir, recentCaseDir]
        )
        given(fileStorageService).contentsOfDirectory(at: .value(usedCaseDir)).willReturn(
            [usedSnapshotURL, unusedSnapshotURL, recentSnapshotURL]
        )
        given(fileStorageService).latestModificationDate(at: .value(usedSnapshotURL)).willReturn(oldDate)
        given(fileStorageService).latestModificationDate(at: .value(unusedSnapshotURL)).willReturn(oldDate)
        given(fileStorageService).latestModificationDate(at: .value(recentSnapshotURL)).willReturn(recentDate)
        given(fileStorageService).latestModificationDate(at: .value(deletedCaseDir)).willReturn(oldDate)
        given(fileStorageService).latestModificationDate(at: .value(recentCaseDir)).willReturn(recentDate)
        given(fileStorageService).remove(at: .any).willReturn()

        // when
        await sut.removeUnusedSnapshots(of: project, at: packageURL)

        // then
        verify(fileStorageService).remove(at: .value(unusedSnapshotURL)).called(.once)
        verify(fileStorageService).remove(at: .value(deletedCaseDir)).called(.once)
        verify(fileStorageService).remove(at: .value(usedSnapshotURL)).called(.never)
        verify(fileStorageService).remove(at: .value(recentSnapshotURL)).called(.never)
        verify(fileStorageService).remove(at: .value(recentCaseDir)).called(.never)
    }
}

// MARK: - Helpers

private extension QampanionProjectManagerTests {
    func makeSUT() -> (
        sut: QampanionProjectManager,
        fileStorageService: MockFileStorageServicing,
    ) {
        let fileStorageService = MockFileStorageServicing()
        let sut = QampanionProjectManager(fileStorageService: fileStorageService)
        return (sut, fileStorageService)
    }

    func makePackageURL() -> URL {
        URL(filePath: "/tmp/TestProject.qpn", directoryHint: .isDirectory)
    }

    func makeProject(name: String, testCases: [TestCase] = []) -> Project {
        Project(
            name: name,
            description: "Project description",
            parameters: ProjectParameters(environments: []),
            testCases: Dictionary(uniqueKeysWithValues: testCases.map { ($0.id.uuidString, $0) }),
            testPlans: [:],
            updatedDate: Date(timeIntervalSince1970: 1_700_000_000).roundedToMilliseconds,
        )
    }

    func makeTestCase(id: TestCase.ID = TestCase.ID(), steps: [StepGroupType] = []) -> TestCase {
        TestCase(
            id: id,
            name: "Test case",
            description: nil,
            steps: steps,
            parameters: TestCaseParameters(),
            defaultValues: TestCaseDefaultValues(),
            deviceParameters: nil,
        )
    }

    func makeStep(id: Step.ID = Step.ID(), hasSnapshot: Bool) -> Step {
        let snapshot = hasSnapshot
            ? SnapshotMetadata(
                size: CGSize(width: 100, height: 200),
                operatingSystem: .ios,
                createdDate: Date(timeIntervalSince1970: 1_700_000_000),
            )
            : nil
        return Step(
            id: id,
            description: "Tap login",
            actions: [],
            excludedZones: [],
            snapshot: snapshot,
            parameters: StepParameters(),
        )
    }
}
