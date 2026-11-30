/*
 RunnerAnnouncementNotice.swift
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
import Observation

@MainActor @Observable
public final class RunnerAnnouncementNotice: Composable {
    private let appStateClient: AppStateClient
    private let nsWorkspaceClient: NSWorkspaceClient
    private let userDefaultsRepository: UserDefaultsRepository
    private let logService: LogService
    private let runnerAnnouncementService: RunnerAnnouncementService

    @ObservationIgnored private var task: Task<Void, Never>?

    public var runnerPreviews: [AnnouncedRunnerPreview]
    public var suppressesNotifications: Bool
    public let action: (Action) async -> Void

    public init(
        _ appDependencies: AppDependencies,
        runnerPreviews: [AnnouncedRunnerPreview] = [],
        suppressesNotifications: Bool? = nil,
        action: @escaping (Action) async -> Void = { _ in }
    ) {
        self.appStateClient = appDependencies.appStateClient
        self.nsWorkspaceClient = appDependencies.nsWorkspaceClient
        self.userDefaultsRepository = .init(appDependencies.userDefaultsClient)
        self.logService = .init(appDependencies)
        self.runnerAnnouncementService = .init(appDependencies)
        self.runnerPreviews = runnerPreviews
        self.suppressesNotifications = suppressesNotifications ?? !userDefaultsRepository.notifiesNewRunners
        self.action = action
    }

    public func reduce(_ action: Action) async {
        switch action {
        case let .viewAppeared(screenName):
            logService.notice(.screenView(name: screenName))
            update(runners: appStateClient.withLock(\.runnerAnnouncements.latestValue) ?? [])
            task?.cancel()
            task = Task.immediate { [weak self, appStateClient] in
                let stream = appStateClient.withLock(\.runnerAnnouncements.stream)
                for await value in stream {
                    self?.update(runners: value)
                }
            }

        case .viewDisappeared:
            task?.cancel()
            task = nil

        case let .suppressNotificationsToggleSwitched(isOn):
            suppressesNotifications = isOn
            runnerAnnouncementService.updateNotifiesNewRunners(!isOn)

        case let .runnerGalleryButtonTapped(dismissWindow):
            _ = nsWorkspaceClient.open(URL.runnerGallery)
            dismissWindow(id: .runnerAnnouncement)
        }
    }

    private func update(runners: [AnnouncedRunner]) {
        suppressesNotifications = !userDefaultsRepository.notifiesNewRunners
        guard runners != runnerPreviews.map(\.runner) else { return }
        runnerPreviews = runners.map { AnnouncedRunnerPreview(runner: $0) }
    }

    public enum Action: Sendable {
        case viewAppeared(String)
        case viewDisappeared
        case suppressNotificationsToggleSwitched(Bool)
        case runnerGalleryButtonTapped(DismissWindowActionWrapper)
    }
}
