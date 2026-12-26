import AllocatedUnfairLock
import AppKit
import DeclaredAgeRange
import Testing

@testable import DataSource
@testable import Model

struct AgeAssuranceServiceTests {
    private func makeService(
        recording callStack: AllocatedUnfairLock<[String]>,
        isEligible: Bool = true,
        isRequired: Bool = true,
        isDirectDistribution: Bool = false,
        hasRequestedAgeRange: Bool = false,
        requestError: AgeRangeService.Error? = nil
    ) -> AgeAssuranceService {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init(isDirectDistribution: isDirectDistribution))
        return AgeAssuranceService(.testDependencies(
            ageRangeServiceClient: testDependency(of: AgeRangeServiceClient.self) {
                $0.isEligibleForAgeFeatures = {
                    callStack.withLock { $0.append("isEligibleForAgeFeatures") }
                    return isEligible
                }
                $0.isDeclaredAgeRangeRequired = {
                    callStack.withLock { $0.append("isDeclaredAgeRangeRequired") }
                    return isRequired
                }
                $0.requestAgeRange = { firstAge, secondAge, thirdAge, _ in
                    let ageGates = [firstAge, secondAge, thirdAge].compactMap(\.self)
                    callStack.withLock { $0.append("requestAgeRange: \(ageGates)") }
                    if let requestError { throw requestError }
                    return .declinedSharing
                }
            },
            appStateClient: .testDependency(appState),
            userDefaultsClient: testDependency(of: UserDefaultsClient.self) {
                $0.bool = { $0 == "HAS_REQUESTED_AGE_RANGE" && hasRequestedAgeRange }
                $0.set = { value, key in
                    let description = "set: \(key), \(value as? Bool == true)"
                    callStack.withLock { $0.append(description) }
                }
            }
        ))
    }

    @MainActor @Test
    func requestAgeRangeIfNeeded_requests_and_records_only_completion_when_required() async throws {
        let callStack = AllocatedUnfairLock<[String]>(initialState: [])
        let sut = makeService(recording: callStack)
        try await sut.requestAgeRangeIfNeeded(in: NSWindow())
        #expect(callStack.withLock(\.self) == [
            "isEligibleForAgeFeatures",
            "isDeclaredAgeRangeRequired",
            "requestAgeRange: [13, 16, 18]",
            "set: HAS_REQUESTED_AGE_RANGE, true",
        ])
    }

    @MainActor @Test
    func requestAgeRangeIfNeeded_does_not_check_requirement_when_not_eligible() async throws {
        let callStack = AllocatedUnfairLock<[String]>(initialState: [])
        let sut = makeService(recording: callStack, isEligible: false)
        try await sut.requestAgeRangeIfNeeded(in: NSWindow())
        #expect(callStack.withLock(\.self) == ["isEligibleForAgeFeatures"])
    }

    @MainActor @Test
    func requestAgeRangeIfNeeded_does_not_request_when_not_required() async throws {
        let callStack = AllocatedUnfairLock<[String]>(initialState: [])
        let sut = makeService(recording: callStack, isRequired: false)
        try await sut.requestAgeRangeIfNeeded(in: NSWindow())
        #expect(callStack.withLock(\.self) == ["isEligibleForAgeFeatures", "isDeclaredAgeRangeRequired"])
    }

    @MainActor @Test
    func requestAgeRangeIfNeeded_does_nothing_when_directly_distributed() async throws {
        let callStack = AllocatedUnfairLock<[String]>(initialState: [])
        let sut = makeService(recording: callStack, isDirectDistribution: true)
        try await sut.requestAgeRangeIfNeeded(in: NSWindow())
        #expect(callStack.withLock(\.self).isEmpty)
    }

    @MainActor @Test
    func requestAgeRangeIfNeeded_does_nothing_when_already_requested() async throws {
        let callStack = AllocatedUnfairLock<[String]>(initialState: [])
        let sut = makeService(recording: callStack, hasRequestedAgeRange: true)
        try await sut.requestAgeRangeIfNeeded(in: NSWindow())
        #expect(callStack.withLock(\.self).isEmpty)
    }

    @MainActor @Test
    func requestAgeRangeIfNeeded_does_not_record_completion_when_request_fails() async {
        let callStack = AllocatedUnfairLock<[String]>(initialState: [])
        let sut = makeService(recording: callStack, requestError: .notAvailable)
        await #expect(throws: AgeRangeService.Error.notAvailable) {
            try await sut.requestAgeRangeIfNeeded(in: NSWindow())
        }
        #expect(callStack.withLock(\.self) == [
            "isEligibleForAgeFeatures",
            "isDeclaredAgeRangeRequired",
            "requestAgeRange: [13, 16, 18]",
        ])
    }
}
