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
    @Test("Should pass assertVisible when the element is found", .timeLimit(.minutes(1)))
    func assertVisiblePassesWhenElementIsFound() async throws {
        // given
        let sut = makeSUT()
        let selector = try ElementSelector(id: "login")
        given(sut).loadUIHierarchy(from: .any).willReturn([rootElement, loginElement])

        // when
        try await sut.assertVisible(selector, on: TestFixtures.device(), interval: .zero)

        // then
        verify(sut).loadUIHierarchy(from: .any).called(1)
    }

    @Test("Should throw elementNotFound after 3 reads when assertVisible finds nothing", .timeLimit(.minutes(1)))
    func assertVisibleThrowsElementNotFoundAfterAllAttempts() async throws {
        // given
        let sut = makeSUT()
        let selector = try ElementSelector(id: "missing")
        given(sut).loadUIHierarchy(from: .any).willReturn([rootElement])

        // when
        await #expect {
            try await sut.assertVisible(selector, on: TestFixtures.device(), interval: .zero)
        } throws: { error in
            guard case let DevicesServiceError.elementNotFound(description) = error else { return false }
            return description == selector.summary
        }

        // then
        verify(sut).loadUIHierarchy(from: .any).called(3)
    }

    @Test("Should pass assertNotVisible at the first read without the element", .timeLimit(.minutes(1)))
    func assertNotVisiblePassesAtFirstReadWithoutElement() async throws {
        // given
        let sut = makeSUT()
        let selector = try ElementSelector(id: "login")
        given(sut).loadUIHierarchy(from: .any).willReturn([rootElement])

        // when
        try await sut.assertNotVisible(selector, on: TestFixtures.device(), interval: .zero)

        // then
        verify(sut).loadUIHierarchy(from: .any).called(1)
    }

    @Test("Should pass assertNotVisible when the element disappears on the second read", .timeLimit(.minutes(1)))
    func assertNotVisiblePassesWhenElementDisappears() async throws {
        // given
        let sut = makeSUT()
        let selector = try ElementSelector(id: "login")
        let loadCount = Mutex(0)
        given(sut).loadUIHierarchy(from: .any).willProduce { _ in
            let count = loadCount.withLock { value -> Int in
                value += 1
                return value
            }
            return count < 2 ? [rootElement, loginElement] : [rootElement]
        }

        // when
        try await sut.assertNotVisible(selector, on: TestFixtures.device(), interval: .zero)

        // then
        verify(sut).loadUIHierarchy(from: .any).called(2)
    }

    @Test("Should throw elementStillVisible after 3 reads when the element stays", .timeLimit(.minutes(1)))
    func assertNotVisibleThrowsElementStillVisibleAfterAllAttempts() async throws {
        // given
        let sut = makeSUT()
        let selector = try ElementSelector(id: "login")
        given(sut).loadUIHierarchy(from: .any).willReturn([rootElement, loginElement])

        // when
        await #expect {
            try await sut.assertNotVisible(selector, on: TestFixtures.device(), interval: .zero)
        } throws: { error in
            guard case let DevicesServiceError.elementStillVisible(description) = error else { return false }
            return description == selector.summary
        }

        // then
        verify(sut).loadUIHierarchy(from: .any).called(3)
    }

    @Test("Should throw the loading error when assertNotVisible cannot read the screen", .timeLimit(.minutes(1)))
    func assertNotVisibleThrowsLoadingError() async throws {
        // given
        let sut = makeSUT()
        let selector = try ElementSelector(id: "login")
        given(sut).loadUIHierarchy(from: .any).willThrow(DevicesServiceError.deviceNotFound)

        // when
        await #expect {
            try await sut.assertNotVisible(selector, on: TestFixtures.device(), interval: .zero)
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
