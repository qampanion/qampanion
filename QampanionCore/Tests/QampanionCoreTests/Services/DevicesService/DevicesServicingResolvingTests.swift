//
//  DevicesServicingResolvingTests.swift
//  Qampanion
//
//  Created by Aleksey Pleshkov on 16.12.2026.
//

import Foundation
import Mockable
@testable import QampanionCore
import Synchronization
import Testing

@Suite("DevicesServicing+Resolving")
struct DevicesServicingResolvingTests {
    @Test("Should return the pixel center of the found element", .timeLimit(.minutes(1)))
    func tapPointReturnsPixelCenterOfFoundElement() async throws {
        // given
        let sut = makeSUT()
        let selector = try ElementSelector(id: "login")
        given(sut).loadUIHierarchy(from: .any).willReturn([rootElement, loginElement])

        // when
        let point = try await sut.tapPoint(for: selector, on: TestFixtures.device())

        // then
        #expect(point == Point(x: 60, y: 40))
    }

    @Test("Should find the element on the second attempt", .timeLimit(.minutes(1)))
    func tapPointRetriesUntilElementAppears() async throws {
        // given
        let sut = makeSUT()
        let selector = try ElementSelector(id: "login")
        let loadCount = Mutex(0)
        let elements = [rootElement, loginElement]
        given(sut).loadUIHierarchy(from: .any).willProduce { _ in
            let count = loadCount.withLock { value -> Int in
                value += 1
                return value
            }
            return count < 2 ? [elements[0]] : elements
        }

        // when
        let point = try await sut.tapPoint(for: selector, on: TestFixtures.device(), interval: .zero)

        // then
        #expect(point == Point(x: 60, y: 40))
        verify(sut).loadUIHierarchy(from: .any).called(2)
    }

    @Test("Should load the hierarchy 3 times and throw elementNotFound when nothing matches", .timeLimit(.minutes(1)))
    func tapPointThrowsElementNotFoundAfterAllAttempts() async throws {
        // given
        let sut = makeSUT()
        let selector = try ElementSelector(id: "missing")
        given(sut).loadUIHierarchy(from: .any).willReturn([rootElement])

        // when
        await #expect {
            try await sut.tapPoint(for: selector, on: TestFixtures.device(), interval: .zero)
        } throws: { error in
            guard case let DevicesServiceError.elementNotFound(description) = error else { return false }
            return description == selector.summary
        }

        // then
        verify(sut).loadUIHierarchy(from: .any).called(3)
    }

    @Test("Should throw the loading error without a retry", .timeLimit(.minutes(1)))
    func tapPointThrowsLoadingErrorWithoutRetry() async throws {
        // given
        let sut = makeSUT()
        let selector = try ElementSelector(id: "login")
        given(sut).loadUIHierarchy(from: .any).willThrow(DevicesServiceError.deviceNotFound)

        // when
        await #expect {
            try await sut.tapPoint(for: selector, on: TestFixtures.device(), interval: .zero)
        } throws: { error in
            guard case DevicesServiceError.deviceNotFound = error else { return false }
            return true
        }

        // then
        verify(sut).loadUIHierarchy(from: .any).called(1)
    }
}

// MARK: - Helpers

private extension DevicesServicingResolvingTests {
    var rootElement: UIElement {
        UIElement(x: 0, y: 0, width: 1000, height: 1000, type: "window", name: "", elementDescription: "")
    }

    var loginElement: UIElement {
        UIElement(
            x: 10,
            y: 20,
            width: 100,
            height: 40,
            type: "button",
            name: "Login",
            elementDescription: "",
            identifier: "login",
        )
    }

    func makeSUT() -> MockDevicesServicing {
        MockDevicesServicing()
    }
}
