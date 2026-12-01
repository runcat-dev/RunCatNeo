import AllocatedUnfairLock
import Testing

@testable import DataSource

struct UserDefaultsRepositoryTests {
    @Test
    func init_registers_notifiesNewRunners_as_enabled() throws {
        let registeredValue = AllocatedUnfairLock<Bool?>(initialState: nil)
        _ = UserDefaultsRepository(testDependency(of: UserDefaultsClient.self) {
            $0.register = { values in
                let value = values["NOTIFIES_NEW_RUNNERS"] as? Bool
                registeredValue.withLock { $0 = value }
            }
        })
        let notifiesNewRunners = try #require(registeredValue.withLock { $0 })
        #expect(notifiesNewRunners)
    }
}
