import AllocatedUnfairLock
import Foundation
import Testing

@testable import DataSource
@testable import Model

struct CustomRunnerSettingsTests {
    private var customRunner: Runner {
        Runner(id: "custom-runner", name: "Custom Runner", isTemplate: false, frameOrder: .custom([0]))
    }

    @MainActor @Test
    func send_viewAppeared_filters_custom_runners() async {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        let customBundle = RunnerBundle(runner: customRunner, frame: .custom(Data()))
        appState.withLock {
            $0.runnerBundleLists.send([
                RunnerBundle(runner: .default, frame: .preset("cat-frame-0")),
                customBundle,
            ])
        }
        let sut = CustomRunnerSettings(.testDependencies(appStateClient: .testDependency(appState)))
        await sut.send(.viewAppeared)
        #expect(sut.customRunnerBundleList == [customBundle])
    }

    @MainActor @Test
    func send_removeCustomRunnerButtonTapped_shows_alert_and_keeps_list_when_edited_runner_is_in_use() async {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        let editedRunner = Runner(id: "custom-runner", name: "Renamed Runner", isTemplate: true, frameOrder: .custom([0]))
        appState.withLock { $0.runnerBundles.send(RunnerBundle(runner: editedRunner, frame: .custom(Data()))) }
        let bundle = RunnerBundle(runner: customRunner, frame: .custom(Data()))
        let sut = CustomRunnerSettings(
            .testDependencies(appStateClient: .testDependency(appState)),
            customRunnerBundleList: [bundle]
        )
        await sut.send(.removeCustomRunnerButtonTapped(customRunner))
        #expect(sut.customRunnerBundleList == [bundle])
        #expect(sut.error == .customRunner(.runnerInUse))
        #expect(sut.showingAlert)
    }

    @MainActor @Test
    func send_removeCustomRunnerButtonTapped_removes_selected_runner() async {
        let appState = AllocatedUnfairLock<AppState>(initialState: .init())
        appState.withLock {
            $0.runnerBundles.send(RunnerBundle(runner: .default, frame: .preset("cat-frame-0")))
        }
        let sut = CustomRunnerSettings(
            .testDependencies(appStateClient: .testDependency(appState)),
            customRunnerBundleList: [RunnerBundle(runner: customRunner, frame: .custom(Data()))]
        )
        await sut.send(.removeCustomRunnerButtonTapped(customRunner))
        #expect(sut.customRunnerBundleList.isEmpty)
        #expect(sut.error == nil)
        #expect(!sut.showingAlert)
    }

    @MainActor @Test
    func send_customRunnerRowMoved_reorders_list_and_persists_new_order() async {
        let json = """
            [
              {
                "id": "first-runner",
                "name": "First Runner",
                "isTemplate": false,
                "frameOrder": [0]
              },
              {
                "id": "second-runner",
                "name": "Second Runner",
                "isTemplate": false,
                "frameOrder": [0]
              }
            ]
            """
        let writtenJSON = AllocatedUnfairLock<String?>(initialState: nil)
        let firstBundle = RunnerBundle(
            runner: Runner(id: "first-runner", name: "First Runner", isTemplate: false, frameOrder: .custom([0])),
            frame: .custom(Data())
        )
        let secondBundle = RunnerBundle(
            runner: Runner(id: "second-runner", name: "Second Runner", isTemplate: false, frameOrder: .custom([0])),
            frame: .custom(Data())
        )
        let sut = CustomRunnerSettings(
            .testDependencies(
                dataClient: testDependency(of: DataClient.self) {
                    $0.read = { url in
                        url.hasPathSuffix("CUSTOM_RUNNERS.json") ? Data(json.utf8) : Data("frame".utf8)
                    }
                    $0.write = { data, _ in
                        writtenJSON.withLock { $0 = String(decoding: data, as: UTF8.self) }
                    }
                },
                fileManagerClient: testDependency(of: FileManagerClient.self) {
                    $0.fileExists = { _ in true }
                }
            ),
            customRunnerBundleList: [firstBundle, secondBundle]
        )
        await sut.send(.customRunnerRowMoved(IndexSet(integer: 1), 0))
        #expect(sut.customRunnerBundleList == [secondBundle, firstBundle])
        let expectedJSON = #"[{"frameOrder":[0],"id":"second-runner","isTemplate":false,"name":"Second Runner"},"#
            + #"{"frameOrder":[0],"id":"first-runner","isTemplate":false,"name":"First Runner"}]"#
        #expect(writtenJSON.withLock(\.self) == expectedJSON)
    }

    @MainActor @Test
    func send_addCustomRunnerButtonTapped_creates_editor() async {
        let sut = CustomRunnerSettings(.testDependencies())
        await sut.send(.addCustomRunnerButtonTapped)
        #expect(sut.customRunnerEditor != nil)
    }

    @MainActor @Test
    func send_customRunnerEditor_cancelButtonTapped_closes_editor() async {
        let sut = CustomRunnerSettings(
            .testDependencies(),
            customRunnerEditor: CustomRunnerEditor(.testDependencies(), id: .init())
        )
        await sut.send(.customRunnerEditor(.cancelButtonTapped))
        #expect(sut.customRunnerEditor == nil)
    }

    @MainActor @Test
    func send_customRunnerEditor_customRunnerSaved_appends_new_bundle_and_closes_editor() async {
        let bundle = RunnerBundle(runner: customRunner, frame: .custom(Data()))
        let sut = CustomRunnerSettings(
            .testDependencies(),
            customRunnerEditor: CustomRunnerEditor(.testDependencies(), id: .init())
        )
        await sut.send(.customRunnerEditor(.customRunnerSaved(bundle)))
        #expect(sut.customRunnerBundleList == [bundle])
        #expect(sut.customRunnerEditor == nil)
    }

    @MainActor @Test
    func send_guidanceButtonTapped_shows_guidance_popover() async {
        let sut = CustomRunnerSettings(.testDependencies())
        await sut.send(.guidanceButtonTapped)
        #expect(sut.showingGuidancePopover)
    }

    @MainActor @Test
    func send_errorOccurred_shows_alert() async {
        let sut = CustomRunnerSettings(.testDependencies())
        await sut.send(.errorOccurred(.customRunner(.runnerInUse)))
        #expect(sut.error == .customRunner(.runnerInUse))
        #expect(sut.showingAlert)
    }

    @MainActor @Test
    func send_editCustomRunnerButtonTapped_creates_editor_filled_with_runner() async throws {
        let sut = CustomRunnerSettings(.testDependencies(
            dataClient: testDependency(of: DataClient.self) {
                $0.read = { _ in Data.image(width: 20, height: 36) }
            },
            fileManagerClient: testDependency(of: FileManagerClient.self) {
                $0.fileExists = { _ in true }
            }
        ))
        await sut.send(.editCustomRunnerButtonTapped(customRunner))
        let editor = try #require(sut.customRunnerEditor)
        #expect(editor.mode == .edit(customRunner))
        #expect(editor.runnerName == "Custom Runner")
        #expect(!editor.isTemplate)
        #expect(editor.frameImages.count == 1)
    }

    @MainActor @Test
    func send_editCustomRunnerButtonTapped_shows_alert_when_frames_cannot_be_loaded() async {
        let sut = CustomRunnerSettings(.testDependencies())
        await sut.send(.editCustomRunnerButtonTapped(customRunner))
        #expect(sut.customRunnerEditor == nil)
        #expect(sut.error == .customRunner(.loadingFailed))
        #expect(sut.showingAlert)
    }

    @MainActor @Test
    func send_customRunnerEditor_customRunnerSaved_replaces_existing_bundle_and_closes_editor() async {
        let otherBundle = RunnerBundle(
            runner: Runner(id: "other-runner", name: "Other Runner", isTemplate: false, frameOrder: .custom([0])),
            frame: .custom(Data())
        )
        let sut = CustomRunnerSettings(
            .testDependencies(),
            customRunnerBundleList: [RunnerBundle(runner: customRunner, frame: .custom(Data())), otherBundle],
            customRunnerEditor: CustomRunnerEditor(.testDependencies(), id: .init())
        )
        let updatedRunner = Runner(id: "custom-runner", name: "Renamed Runner", isTemplate: true, frameOrder: .custom([0]))
        let updatedBundle = RunnerBundle(runner: updatedRunner, frame: .custom(Data("png".utf8)))
        await sut.send(.customRunnerEditor(.customRunnerSaved(updatedBundle)))
        #expect(sut.customRunnerBundleList == [updatedBundle, otherBundle])
        #expect(sut.customRunnerEditor == nil)
    }

    @MainActor @Test
    func send_importRunnerArchiveButtonTapped_shows_file_importer() async {
        let sut = CustomRunnerSettings(.testDependencies())
        await sut.send(.importRunnerArchiveButtonTapped)
        #expect(sut.showingFileImporter)
    }

    @MainActor @Test
    func send_fileImporterResponse_opens_editor_filled_from_runner_archive() async throws {
        let archive = Data.zipArchive([
            ZIPFixtureEntry(name: "metadata.json", contents: Data.runnerMetadata(type: "color", displayName: #"{"en": "Tester"}"#)),
            ZIPFixtureEntry(name: "frames/tester-frame-0.png", contents: Data.image(width: 30, height: 36)),
            ZIPFixtureEntry(name: "frames/tester-frame-1.png", contents: Data.image(width: 30, height: 36)),
        ])
        let accessEvents = AllocatedUnfairLock<[String]>(initialState: [])
        let sut = CustomRunnerSettings(.testDependencies(
            dataClient: testDependency(of: DataClient.self) {
                $0.read = { _ in archive }
            },
            fileManagerClient: testDependency(of: FileManagerClient.self) {
                $0.attributesOfItem = { _ in [.size: archive.count] }
            },
            urlClient: testDependency(of: URLClient.self) {
                $0.startAccessingSecurityScopedResource = { _ in
                    accessEvents.withLock { $0.append("start") }
                    return true
                }
                $0.stopAccessingSecurityScopedResource = { _ in
                    accessEvents.withLock { $0.append("stop") }
                }
            }
        ))
        await sut.send(.fileImporterResponse(.success(URL(filePath: "/tmp/tester.zip"))))
        let customRunnerEditor = try #require(sut.customRunnerEditor)
        #expect(customRunnerEditor.runnerName == "Tester")
        #expect(customRunnerEditor.mode == .add)
        #expect(!customRunnerEditor.isTemplate)
        #expect(customRunnerEditor.frameImages.count == 2)
        #expect(accessEvents.withLock(\.self) == ["start", "stop"])
    }

    @MainActor @Test
    func send_fileImporterResponse_shows_alert_when_archive_is_invalid() async {
        let sut = CustomRunnerSettings(.testDependencies(
            dataClient: testDependency(of: DataClient.self) {
                $0.read = { _ in Data("not a zip archive".utf8) }
            },
            fileManagerClient: testDependency(of: FileManagerClient.self) {
                $0.attributesOfItem = { _ in [.size: 17] }
            },
            urlClient: testDependency(of: URLClient.self) {
                $0.startAccessingSecurityScopedResource = { _ in true }
            }
        ))
        await sut.send(.fileImporterResponse(.success(URL(filePath: "/tmp/invalid.zip"))))
        #expect(sut.customRunnerEditor == nil)
        #expect(sut.error == .customRunner(.invalidRunnerArchive))
        #expect(sut.showingAlert)
    }

    @MainActor @Test
    func send_fileImporterResponse_shows_alert_without_reading_when_archive_exceeds_size_limit() async {
        let readCount = AllocatedUnfairLock<Int>(initialState: 0)
        let sut = CustomRunnerSettings(.testDependencies(
            dataClient: testDependency(of: DataClient.self) {
                $0.read = { _ in
                    readCount.withLock { $0 += 1 }
                    return Data()
                }
            },
            fileManagerClient: testDependency(of: FileManagerClient.self) {
                $0.attributesOfItem = { _ in [.size: ArchivedRunner.maxFileSize + 1] }
            },
            urlClient: testDependency(of: URLClient.self) {
                $0.startAccessingSecurityScopedResource = { _ in true }
            }
        ))
        await sut.send(.fileImporterResponse(.success(URL(filePath: "/tmp/tester.zip"))))
        #expect(sut.customRunnerEditor == nil)
        #expect(sut.error == .customRunner(.invalidRunnerArchive))
        #expect(sut.showingAlert)
        #expect(readCount.withLock(\.self) == 0)
    }

    @MainActor @Test
    func send_fileImporterResponse_shows_loadingFailed_alert_when_file_access_is_denied() async {
        let sut = CustomRunnerSettings(.testDependencies())
        await sut.send(.fileImporterResponse(.success(URL(filePath: "/tmp/tester.zip"))))
        #expect(sut.customRunnerEditor == nil)
        #expect(sut.error == .customRunner(.loadingFailed))
        #expect(sut.showingAlert)
    }

    @MainActor @Test
    func send_fileImporterResponse_shows_loadingFailed_alert_when_file_cannot_be_read() async {
        let sut = CustomRunnerSettings(.testDependencies(
            fileManagerClient: testDependency(of: FileManagerClient.self) {
                $0.attributesOfItem = { _ in throw CocoaError(.fileNoSuchFile) }
            },
            urlClient: testDependency(of: URLClient.self) {
                $0.startAccessingSecurityScopedResource = { _ in true }
            }
        ))
        await sut.send(.fileImporterResponse(.success(URL(filePath: "/tmp/tester.zip"))))
        #expect(sut.customRunnerEditor == nil)
        #expect(sut.error == .customRunner(.loadingFailed))
        #expect(sut.showingAlert)
    }

    @MainActor @Test
    func send_fileImporterResponse_shows_loadingFailed_alert_when_file_importer_fails() async {
        let sut = CustomRunnerSettings(.testDependencies())
        await sut.send(.fileImporterResponse(.failure(CocoaError(.fileReadUnknown))))
        #expect(sut.error == .customRunner(.loadingFailed))
        #expect(sut.showingAlert)
    }
}
