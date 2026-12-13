import AllocatedUnfairLock
import Foundation
import Testing

@testable import DataSource
@testable import Model

struct GeneralSettingsTests {
    @MainActor @Test
    func send_viewAppeared_reloads_launch_at_login_after_external_changes() async {
        let enabled = AllocatedUnfairLock(initialState: true)
        let sut = GeneralSettings(.testDependencies(
            smAppServiceClient: testDependency(of: SMAppServiceClient.self) {
                $0.status = { enabled.withLock(\.self) ? .enabled : .requiresApproval }
            }
        ))
        await sut.send(.viewAppeared("GeneralSettingsTests"))
        #expect(sut.launchesAtLogin)
        enabled.withLock { $0 = false }
        await sut.send(.viewAppeared("GeneralSettingsTests"))
        #expect(!sut.launchesAtLogin)
        enabled.withLock { $0 = true }
        await sut.send(.viewAppeared("GeneralSettingsTests"))
        #expect(sut.launchesAtLogin)
    }

    @MainActor @Test
    func send_updateIntervalPickerSelected_persists_and_restarts_monitoring() async {
        let setCallStack = AllocatedUnfairLock<[String]>(initialState: [])
        let monitoringEvents = AllocatedUnfairLock<[String]>(initialState: [])
        let sut = GeneralSettings(.testDependencies(
            systemInfoObserverClient: testDependency(of: SystemInfoObserverClient.self) {
                $0.stopMonitoring = {
                    monitoringEvents.withLock { $0.append("stop") }
                }
                $0.startMonitoring = { interval in
                    monitoringEvents.withLock { $0.append("start: \(interval)") }
                }
            },
            userDefaultsClient: testDependency(of: UserDefaultsClient.self) {
                $0.integer = { _ in 3 }
                $0.set = { value, key in
                    let entry = "set: \(key) = \(value ?? "nil")"
                    setCallStack.withLock { $0.append(entry) }
                }
            }
        ))
        await sut.send(.updateIntervalPickerSelected(.threeSeconds))
        #expect(sut.updateInterval == .threeSeconds)
        #expect(setCallStack.withLock(\.self) == ["set: UPDATE_INTERVAL = 3"])
        #expect(monitoringEvents.withLock(\.self) == ["stop", "start: 3.0"])
    }

    @MainActor @Test
    func send_launchAtLoginToggleSwitched_enables_when_register_succeeds() async {
        let registered = AllocatedUnfairLock(initialState: false)
        let sut = GeneralSettings(.testDependencies(
            smAppServiceClient: testDependency(of: SMAppServiceClient.self) {
                $0.status = { registered.withLock(\.self) ? .enabled : .notRegistered }
                $0.register = { registered.withLock { $0 = true } }
            }
        ))
        await sut.send(.launchAtLoginToggleSwitched(true))
        #expect(sut.launchesAtLogin)
    }

    @MainActor @Test
    func send_launchAtLoginToggleSwitched_keeps_actual_status_when_register_fails() async {
        let sut = GeneralSettings(.testDependencies(
            smAppServiceClient: testDependency(of: SMAppServiceClient.self) {
                $0.status = { .notRegistered }
                $0.register = { throw URLError(.unknown) }
            }
        ))
        await sut.send(.launchAtLoginToggleSwitched(true))
        #expect(!sut.launchesAtLogin)
    }

    @MainActor @Test
    func send_viewAppeared_reloads_notifiesNewRunners() async {
        let sut = GeneralSettings(
            .testDependencies(userDefaultsClient: testDependency(of: UserDefaultsClient.self) {
                $0.bool = { $0 == "NOTIFIES_NEW_RUNNERS" }
            }),
            notifiesNewRunners: false
        )
        await sut.send(.viewAppeared("GeneralSettingsTests"))
        #expect(sut.notifiesNewRunners)
    }

    @MainActor @Test(arguments: [
        (true, ["set: LATEST_KNOWN_RUNNER_RELEASED_DATE = 1970-01-01 00:16:40 +0000", "set: NOTIFIES_NEW_RUNNERS = true"]),
        (false, ["set: NOTIFIES_NEW_RUNNERS = false"]),
    ])
    func send_notifyNewRunnersToggleSwitched_persists_setting(isOn: Bool, expectedCalls: [String]) async {
        let callStack = AllocatedUnfairLock<[String]>(initialState: [])
        let sut = GeneralSettings(.testDependencies(
            dateClient: testDependency(of: DateClient.self) {
                $0.now = { Date(timeIntervalSince1970: 1000) }
            },
            userDefaultsClient: testDependency(of: UserDefaultsClient.self) {
                $0.set = { value, key in
                    let entry = "set: \(key) = \(value ?? "nil")"
                    callStack.withLock { $0.append(entry) }
                }
            }
        ))
        await sut.send(.notifyNewRunnersToggleSwitched(isOn))
        #expect(sut.notifiesNewRunners == isOn)
        #expect(callStack.withLock(\.self) == expectedCalls)
    }
}
