/*
 RunnerAnnouncementService.swift
 Model

 Created by Takuto Nakamura on 2026/12/01.
 Copyright 2026 Kyome22 (Takuto Nakamura)

 Licensed under the Apache License, Version 2.0 (the "License");
 you may not use this file except in compliance with the License.
 You may obtain a copy of the License at

 http://www.apache.org/licenses/LICENSE-2.0

 Unless required by applicable law or agreed to in writing, software
 distributed under the License is distributed on an "AS IS" BASIS,
 WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 See the License for the specific language governing permissions and
 limitations under the License.
 */

import DataSource
import Foundation
import ImageIO

struct RunnerAnnouncementService {
    private let appStateClient: AppStateClient
    private let dateClient: DateClient
    private let urlSessionClient: URLSessionClient
    private let userDefaultsRepository: UserDefaultsRepository
    private let logService: LogService

    init(_ appDependencies: AppDependencies) {
        self.appStateClient = appDependencies.appStateClient
        self.dateClient = appDependencies.dateClient
        self.urlSessionClient = appDependencies.urlSessionClient
        self.userDefaultsRepository = .init(appDependencies.userDefaultsClient)
        self.logService = .init(appDependencies)
    }

    func updateNotifiesNewRunners(_ isOn: Bool) {
        if isOn {
            userDefaultsRepository.latestKnownRunnerReleasedDate = dateClient.now()
        }
        userDefaultsRepository.notifiesNewRunners = isOn
    }

    func checkForAnnouncement(languageCode: String?) async {
        let alwaysShowsAnnouncement = ProcessInfo.alwaysShowsRunnerAnnouncement
        guard alwaysShowsAnnouncement || userDefaultsRepository.notifiesNewRunners else { return }
        let storedReleasedDate = userDefaultsRepository.latestKnownRunnerReleasedDate
        guard let latestKnownReleasedDate = alwaysShowsAnnouncement ? .distantPast : storedReleasedDate else {
            userDefaultsRepository.latestKnownRunnerReleasedDate = dateClient.now()
            return
        }
        do {
            let newItems = try await fetchManifest().runners
                .filter { $0.releasedDate > latestKnownReleasedDate }
                .sorted { ($1.releasedDate, $0.id) < ($0.releasedDate, $1.id) }
            guard let newestItem = newItems.first else { return }
            let ids = newItems.prefix(AnnouncedRunner.maxCount).map(\.id)
            let runners = try await fetchRunners(ids: ids, languageCode: languageCode)
            if !alwaysShowsAnnouncement {
                guard userDefaultsRepository.notifiesNewRunners,
                      userDefaultsRepository.latestKnownRunnerReleasedDate == latestKnownReleasedDate else {
                    return
                }
                userDefaultsRepository.latestKnownRunnerReleasedDate = newestItem.releasedDate
            }
            appStateClient.send(\.runnerAnnouncements, runners)
        } catch {
            logService.error(.checkingRunnerAnnouncementFailed(error))
        }
    }

    private func fetchManifest() async throws -> RunnerGalleryManifest {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try await decoder.decode(RunnerGalleryManifest.self, from: fetchData(from: .runnerGalleryManifest))
    }

    private func fetchRunners(ids: [String], languageCode: String?) async throws -> [AnnouncedRunner] {
        try await withThrowingTaskGroup(of: AnnouncedRunner.self) { group in
            for id in ids {
                group.addTask {
                    try await fetchRunner(id: id, languageCode: languageCode)
                }
            }
            let runners = try await group.reduce(into: [String: AnnouncedRunner]()) { $0[$1.id] = $1 }
            return ids.compactMap { runners[$0] }
        }
    }

    private func fetchRunner(id: String, languageCode: String?) async throws -> AnnouncedRunner {
        let metadataData = try await fetchData(from: .runnerGalleryMetadata(id: id))
        let metadata = try JSONDecoder().decode(RunnerMetadata.self, from: metadataData)
        guard let displayName = metadata.localizedDisplayName(languageCode: languageCode) else {
            throw URLError(.cannotParseResponse)
        }
        let previewData = try? await fetchData(from: .runnerGalleryPreview(id: id))
        return AnnouncedRunner(
            id: id,
            displayName: displayName,
            author: metadata.author,
            isTemplate: metadata.type.isTemplate,
            previewFrames: previewData.map(makePreviewFrames(from:)) ?? []
        )
    }

    private func fetchData(from url: URL) async throws -> Data {
        let (data, response) = try await urlSessionClient.data(url)
        guard let response = response as? HTTPURLResponse, response.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return data
    }

    private func makePreviewFrames(from data: Data) -> [PreviewFrame] {
        guard let imageSource = CGImageSourceCreateWithData(data as CFData, nil) else { return [] }
        return (0 ..< CGImageSourceGetCount(imageSource)).compactMap { index in
            guard let cgImage = CGImageSourceCreateImageAtIndex(imageSource, index, nil) else { return nil }
            return PreviewFrame(cgImage: cgImage, duration: frameDuration(at: index, in: imageSource))
        }
    }

    private func frameDuration(at index: Int, in imageSource: CGImageSource) -> Double {
        let properties = CGImageSourceCopyPropertiesAtIndex(imageSource, index, nil) as? [CFString: Any]
        let pngProperties = properties?[kCGImagePropertyPNGDictionary] as? [CFString: Any]
        let delayTime = pngProperties?[kCGImagePropertyAPNGUnclampedDelayTime] as? Double
        return max(delayTime ?? .zero, PreviewFrame.minDuration)
    }
}
