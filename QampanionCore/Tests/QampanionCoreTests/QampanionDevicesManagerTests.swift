//
//  QampanionDevicesManagerTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 21.12.2026.
//

import Mockable
@testable import QampanionCore
import Testing

@Suite("QampanionDevicesManager")
struct QampanionDevicesManagerTests {
    @Test("Should report the missing macOS permissions when it takes a snapshot of This Mac", .timeLimit(.minutes(1)))
    func takeSnapshotReportsMissingPermissions() async {
        // given
        let macOSDevicesService = MockDevicesServicing()
        given(macOSDevicesService).loadStatus(for: .any).willReturn(.shutdown)
        given(macOSDevicesService).takeSnapshot(from: .any)
            .willThrow(DevicesServiceError.macOSPermissionsMissing([.accessibility]))
        let sut = makeSUT(macOSDevicesService: macOSDevicesService)

        // when
        await #expect {
            try await sut.takeSnapshot(from: TestFixtures.device(operatingSystem: .macos, kind: .physical))
        } throws: { error in
            // then
            guard
                case let .internalError(underlyingError) = error as? QampanionDevicesManagerError,
                case .macOSPermissionsMissing = underlyingError as? DevicesServiceError
            else {
                return false
            }
            return true
        }
    }
}

// MARK: - Helpers

private extension QampanionDevicesManagerTests {
    func makeSUT(macOSDevicesService: MockDevicesServicing) -> QampanionDevicesManager {
        QampanionDevicesManager(
            appleDevicesService: MockDevicesServicing(),
            androidDevicesService: MockDevicesServicing(),
            macOSDevicesService: macOSDevicesService,
            macOSPermissionsService: MockMacOSPermissionsServicing(),
        )
    }
}
