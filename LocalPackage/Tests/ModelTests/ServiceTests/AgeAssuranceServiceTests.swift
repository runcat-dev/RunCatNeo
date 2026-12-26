import AllocatedUnfairLock
import Testing

@testable import DataSource
@testable import Model

struct AgeAssuranceServiceTests {
    private func makeService(
        recording callStack: AllocatedUnfairLock<[String]> = .init(initialState: []),
        isEligible: Bool = true,
        isRequired: Bool = true,
        isDirectDistribution: Bool = false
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
            },
            appStateClient: .testDependency(appState)
        ))
    }

    @Test
    func needsAgeRangeRequest_returns_true_when_eligible_and_required() async throws {
        let sut = makeService()
        let actual = try await sut.needsAgeRangeRequest()
        #expect(actual)
    }

    @Test
    func needsAgeRangeRequest_returns_false_without_checking_requirement_when_not_eligible() async throws {
        let callStack = AllocatedUnfairLock<[String]>(initialState: [])
        let sut = makeService(recording: callStack, isEligible: false)
        let actual = try await sut.needsAgeRangeRequest()
        #expect(!actual)
        #expect(callStack.withLock(\.self) == ["isEligibleForAgeFeatures"])
    }

    @Test
    func needsAgeRangeRequest_returns_false_when_not_required() async throws {
        let sut = makeService(isRequired: false)
        let actual = try await sut.needsAgeRangeRequest()
        #expect(!actual)
    }

    @Test
    func needsAgeRangeRequest_returns_false_without_any_check_when_directly_distributed() async throws {
        let callStack = AllocatedUnfairLock<[String]>(initialState: [])
        let sut = makeService(recording: callStack, isDirectDistribution: true)
        let actual = try await sut.needsAgeRangeRequest()
        #expect(!actual)
        #expect(callStack.withLock(\.self).isEmpty)
    }
}
