import AllocatedUnfairLock
import Foundation
import Testing

@testable import DataSource
@testable import Model

struct RunnerAnnouncementNoticeTests {
    @MainActor @Test
    func send_viewAppeared_loads_latest_runners_and_observes_stream_until_viewDisappeared() async {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        appState.withLock { $0.runnerAnnouncements.send([.dummy(id: "sushi")]) }
        let sut = RunnerAnnouncementNotice(.testDependencies(appStateClient: .testDependency(appState)))
        await sut.send(.viewAppeared("RunnerAnnouncementNoticeTests"))
        #expect(sut.runnerPreviews.map(\.runner.id) == ["sushi"])
        appState.withLock { $0.runnerAnnouncements.send([.dummy(id: "bird"), .dummy(id: "fox")]) }
        await waitUntil { sut.runnerPreviews.count == 2 }
        #expect(sut.runnerPreviews.map(\.runner.id) == ["bird", "fox"])
        await sut.send(.viewDisappeared)
        appState.withLock { $0.runnerAnnouncements.send([.dummy(id: "deer")]) }
        try? await Task.sleep(for: .milliseconds(100))
        #expect(sut.runnerPreviews.map(\.runner.id) == ["bird", "fox"])
    }

    @MainActor @Test
    func send_viewAppeared_reloads_suppressesNotifications() async {
        let sut = RunnerAnnouncementNotice(
            .testDependencies(userDefaultsClient: testDependency(of: UserDefaultsClient.self) {
                $0.bool = { $0 == "NOTIFIES_NEW_RUNNERS" }
            }),
            suppressesNotifications: true
        )
        await sut.send(.viewAppeared("RunnerAnnouncementNoticeTests"))
        #expect(!sut.suppressesNotifications)
        await sut.send(.viewDisappeared)
    }

    @MainActor @Test(arguments: [
        (true, ["set: NOTIFIES_NEW_RUNNERS = false"]),
        (false, ["set: LATEST_KNOWN_RUNNER_RELEASED_DATE = 1970-01-01 00:16:40 +0000", "set: NOTIFIES_NEW_RUNNERS = true"]),
    ])
    func send_suppressNotificationsToggleSwitched_persists_setting(isOn: Bool, expectedCalls: [String]) async {
        let callStack = AllocatedUnfairLock<[String]>(initialState: [])
        let sut = RunnerAnnouncementNotice(.testDependencies(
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
        await sut.send(.suppressNotificationsToggleSwitched(isOn))
        #expect(sut.suppressesNotifications == isOn)
        #expect(callStack.withLock(\.self) == expectedCalls)
    }

    @MainActor @Test
    func send_runnerGalleryButtonTapped_opens_gallery_and_dismisses_window() async {
        let callStack = AllocatedUnfairLock<[String]>(initialState: [])
        let sut = RunnerAnnouncementNotice(.testDependencies(
            nsWorkspaceClient: testDependency(of: NSWorkspaceClient.self) {
                $0.open = { url in
                    callStack.withLock { $0.append("open: \(url)") }
                    return true
                }
            }
        ))
        await sut.send(.runnerGalleryButtonTapped(.init { id in
            callStack.withLock { $0.append("dismissWindow: \(id)") }
        }))
        #expect(callStack.withLock(\.self) == [
            "open: \(URL.runnerGallery)",
            "dismissWindow: RUNNER_ANNOUNCEMENT",
        ])
    }
}
