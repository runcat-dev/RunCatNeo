import AllocatedUnfairLock
import Foundation
import Testing

@testable import DataSource
@testable import Model

struct RunnerAnnouncementServiceTests {
    @Test
    func checkForAnnouncement_does_nothing_when_notifications_are_off() async throws {
        let gallery = Gallery(notifiesNewRunners: false)
        try await gallery.sut.checkForAnnouncement()
        #expect(gallery.requestedPaths.withLock(\.self).isEmpty)
        #expect(gallery.latestKnownDate.withLock(\.self) == Gallery.baseDate)
        #expect(gallery.announcedRunners == nil)
    }

    @Test
    func checkForAnnouncement_stores_current_date_without_request_on_first_check() async throws {
        let gallery = Gallery(latestKnownDate: nil)
        try await gallery.sut.checkForAnnouncement()
        #expect(gallery.requestedPaths.withLock(\.self).isEmpty)
        #expect(gallery.latestKnownDate.withLock(\.self) == Gallery.currentDate)
        #expect(gallery.announcedRunners == nil)
    }

    @Test
    func checkForAnnouncement_announces_nothing_when_no_runner_is_newer() async throws {
        let gallery = Gallery(releasedTimes: ["old": -1, "same": 0])
        try await gallery.sut.checkForAnnouncement()
        #expect(gallery.requestedPaths.withLock(\.self) == ["manifest.json"])
        #expect(gallery.latestKnownDate.withLock(\.self) == Gallery.baseDate)
        #expect(gallery.announcedRunners == nil)
    }

    @Test
    func checkForAnnouncement_sorts_by_newest_date_then_id_and_updates_date() async throws {
        let gallery = Gallery(releasedTimes: ["old": -1, "a": 10, "c": 20, "b": 20])
        try await gallery.sut.checkForAnnouncement()
        #expect(gallery.announcedRunners?.map(\.id) == ["b", "c", "a"])
        #expect(gallery.latestKnownDate.withLock(\.self) == Gallery.baseDate.addingTimeInterval(20))
    }

    @Test
    func checkForAnnouncement_limits_runners_and_does_not_carry_over_the_rest() async throws {
        let gallery = Gallery(releasedTimes: ["a": 1, "b": 2, "c": 3, "d": 4, "e": 5, "f": 6, "g": 7])
        try await gallery.sut.checkForAnnouncement()
        #expect(gallery.announcedRunners?.map(\.id) == ["g", "f", "e", "d", "c"])
        #expect(gallery.requestedPaths.withLock { paths in paths.allSatisfy { !$0.hasPrefix("a/") && !$0.hasPrefix("b/") } })
        gallery.requestedPaths.withLock { $0 = [] }
        try await gallery.sut.checkForAnnouncement()
        #expect(gallery.requestedPaths.withLock(\.self) == ["manifest.json"])
    }

    @Test(arguments: [("ja", "テスター"), ("xx", "Tester"), (nil, "Tester")] as [(String?, String)])
    func checkForAnnouncement_reads_archive_in_app_language(languageCode: String?, displayName: String) async throws {
        let gallery = Gallery(releasedTimes: ["a": 1])
        gallery.appState.withLock { $0.languageCode = languageCode }
        try await gallery.sut.checkForAnnouncement()
        let runner = try #require(gallery.announcedRunners?.first)
        #expect(runner.id == "a")
        #expect(runner.displayName == displayName)
        #expect(runner.author == "Tester")
        #expect(runner.isTemplate)
        #expect(runner.frameImages.map(\.cgImage.width) == [10, 20])
        #expect(gallery.requestedPaths.withLock(\.self) == ["manifest.json", "a/a.zip"])
    }

    @Test(arguments: [
        ("manifest.json", 404, nil),
        ("manifest.json", 200, Data("broken".utf8)),
        (
            "manifest.json",
            200,
            Data(#"{"runners": [{"id": "a", "releasedDate": "2030-01-01T00:00:00Z"}, {"id": "b"}]}"#.utf8)
        ),
        ("b/b.zip", 404, nil),
        ("b/b.zip", 200, Data("broken".utf8)),
        ("b/b.zip", 200, .runnerArchive(metadata: #"{"author": "Tester", "displayName": {}, "type": "color"}"#)),
        ("b/b.zip", 200, .runnerArchive(metadata: #"{"displayName": {"en": "Tester"}, "type": "color"}"#)),
    ] as [(String, Int, Data?)])
    func checkForAnnouncement_keeps_date_and_retries_after_failure(
        path: String,
        statusCode: Int,
        body: Data?
    ) async throws {
        let gallery = Gallery(releasedTimes: ["a": 1, "b": 2])
        let validResponse = gallery.responses.withLock { $0[path] }
        gallery.setResponse(path, statusCode: statusCode, data: body ?? validResponse?.data ?? Data())
        await #expect(throws: (any Error).self) {
            try await gallery.sut.checkForAnnouncement()
        }
        #expect(gallery.latestKnownDate.withLock(\.self) == Gallery.baseDate)
        #expect(gallery.announcedRunners == nil)
        gallery.responses.withLock { $0[path] = validResponse }
        try await gallery.sut.checkForAnnouncement()
        #expect(gallery.announcedRunners?.map(\.id) == ["b", "a"])
    }

    @Test
    func checkForAnnouncement_announces_nothing_when_turned_off_during_request() async throws {
        let gallery = Gallery(releasedTimes: ["a": 1])
        gallery.requestHandler.withLock {
            $0 = { gallery.sut.updateNotifiesNewRunners(false) }
        }
        try await gallery.sut.checkForAnnouncement()
        #expect(gallery.latestKnownDate.withLock(\.self) == Gallery.baseDate)
        #expect(gallery.announcedRunners == nil)
    }

    @Test
    func checkForAnnouncement_keeps_current_date_when_turned_off_and_on_during_request() async throws {
        let gallery = Gallery(releasedTimes: ["a": 1])
        gallery.requestHandler.withLock {
            $0 = {
                gallery.sut.updateNotifiesNewRunners(false)
                gallery.sut.updateNotifiesNewRunners(true)
            }
        }
        try await gallery.sut.checkForAnnouncement()
        #expect(gallery.latestKnownDate.withLock(\.self) == Gallery.currentDate)
        #expect(gallery.announcedRunners == nil)
    }

    @Test
    func updateNotifiesNewRunners_skips_runners_released_while_off() async throws {
        let gallery = Gallery(notifiesNewRunners: false, releasedTimes: ["a": 1])
        gallery.sut.updateNotifiesNewRunners(true)
        try await gallery.sut.checkForAnnouncement()
        #expect(gallery.latestKnownDate.withLock(\.self) == Gallery.currentDate)
        #expect(gallery.announcedRunners == nil)
    }
}

private struct Gallery {
    static let baseDate = Date(timeIntervalSince1970: 1_800_000_000)
    static let currentDate = baseDate.addingTimeInterval(1000)

    let appState = AllocatedUnfairLock<AppState>(initialState: .init())
    let notifiesNewRunners: AllocatedUnfairLock<Bool>
    let latestKnownDate: AllocatedUnfairLock<Date?>
    let responses: AllocatedUnfairLock<[String: Response]>
    let requestedPaths = AllocatedUnfairLock<[String]>(initialState: [])
    let requestHandler = AllocatedUnfairLock<(@Sendable () -> Void)?>(initialState: nil)

    var announcedRunners: [GalleryRunner]? {
        appState.withLock(\.runnerAnnouncements.latestValue)
    }

    var sut: RunnerAnnouncementService {
        RunnerAnnouncementService(.testDependencies(
            appStateClient: .testDependency(appState),
            dateClient: testDependency(of: DateClient.self) {
                $0.now = { Self.currentDate }
            },
            urlSessionClient: testDependency(of: URLSessionClient.self) {
                $0.data = { [requestedPaths, responses, requestHandler] url in
                    let path = String(url.path().trimmingPrefix("/RunnerGallery/runners/"))
                    requestedPaths.withLock { $0.append(path) }
                    let handleRequest = requestHandler.withLock { $0 }
                    handleRequest?()
                    guard let response = responses.withLock({ $0[path] }),
                          let urlResponse = HTTPURLResponse(
                              url: url,
                              statusCode: response.statusCode,
                              httpVersion: nil,
                              headerFields: nil
                          ) else {
                        throw URLError(.fileDoesNotExist)
                    }
                    return (response.data, urlResponse)
                }
            },
            userDefaultsClient: testDependency(of: UserDefaultsClient.self) {
                $0.bool = { [notifiesNewRunners] key in
                    key == "NOTIFIES_NEW_RUNNERS" && notifiesNewRunners.withLock(\.self)
                }
                $0.object = { [latestKnownDate] key in
                    key == "LATEST_KNOWN_RUNNER_RELEASED_DATE" ? latestKnownDate.withLock(\.self) : nil
                }
                $0.set = { [notifiesNewRunners, latestKnownDate] value, key in
                    if key == "NOTIFIES_NEW_RUNNERS", let isOn = value as? Bool {
                        notifiesNewRunners.withLock { $0 = isOn }
                    }
                    if key == "LATEST_KNOWN_RUNNER_RELEASED_DATE", let date = value as? Date {
                        latestKnownDate.withLock { $0 = date }
                    }
                }
            }
        ))
    }

    init(
        notifiesNewRunners: Bool = true,
        latestKnownDate: Date? = baseDate,
        releasedTimes: [String: Double] = [:]
    ) {
        self.notifiesNewRunners = .init(initialState: notifiesNewRunners)
        self.latestKnownDate = .init(initialState: latestKnownDate)
        let items = releasedTimes.map { id, time in
            let releasedDate = Self.baseDate.addingTimeInterval(time).formatted(.iso8601)
            return #"{"id": "\#(id)", "releasedDate": "\#(releasedDate)"}"#
        }
        let manifest = Data(#"{"runners": [\#(items.joined(separator: ","))]}"#.utf8)
        var responses = ["manifest.json": Response(data: manifest)]
        for id in releasedTimes.keys {
            responses["\(id)/\(id).zip"] = Response(data: .runnerArchive())
        }
        self.responses = .init(initialState: responses)
    }

    func setResponse(_ path: String, statusCode: Int = 200, data: Data) {
        responses.withLock { $0[path] = Response(statusCode: statusCode, data: data) }
    }

    struct Response: Sendable {
        var statusCode = 200
        var data: Data
    }
}

extension Data {
    fileprivate static func runnerArchive(metadata: String? = nil) -> Data {
        zipArchive([
            ZIPFixtureEntry(name: "metadata.json", contents: metadata.map { Data($0.utf8) } ?? runnerMetadata()),
            ZIPFixtureEntry(name: "frames/tester-frame-0.png", contents: image(width: 10, height: 36)),
            ZIPFixtureEntry(name: "frames/tester-frame-1.png", contents: image(width: 20, height: 36)),
        ])
    }
}
