/*
 AnnouncedRunnerPreview.swift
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
import Observation

@MainActor @Observable
public final class AnnouncedRunnerPreview: Composable, Identifiable {
    @ObservationIgnored private var task: Task<Void, Never>?

    public let runner: AnnouncedRunner
    public var currentFrame: PreviewFrame?
    public let action: (Action) async -> Void

    public init(
        runner: AnnouncedRunner,
        currentFrame: PreviewFrame? = nil,
        action: @escaping (Action) async -> Void = { _ in }
    ) {
        self.runner = runner
        self.currentFrame = currentFrame ?? runner.previewFrames.first
        self.action = action
    }

    public func reduce(_ action: Action) async {
        switch action {
        case .viewAppeared:
            task?.cancel()
            guard runner.previewFrames.count > 1 else { return }
            task = Task { [weak self, previewFrames = runner.previewFrames] in
                while !Task.isCancelled {
                    for previewFrame in previewFrames {
                        self?.currentFrame = previewFrame
                        do {
                            try await Task.sleep(for: .seconds(previewFrame.duration))
                        } catch {
                            return
                        }
                    }
                }
            }

        case .viewDisappeared:
            task?.cancel()
            task = nil
        }
    }

    public enum Action: Sendable {
        case viewAppeared
        case viewDisappeared
    }
}
