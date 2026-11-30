/*
 RunnerAnnouncementView.swift
 UserInterface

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

import Model
import SwiftUI

struct RunnerAnnouncementView: View {
    @Environment(\.dismissWindow) private var dismissWindow
    @StateObject var store: RunnerAnnouncementNotice

    var body: some View {
        VStack(spacing: 20) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 64, height: 64)
            Text("newRunnersTitle", bundle: .module)
                .font(.title2)
                .fontWeight(.bold)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 12) {
                ForEach(store.runners) { runner in
                    GalleryRunnerView(runner: runner, isAnimating: store.isVisible)
                }
            }
            Button {
                Task {
                    await store.send(.runnerGalleryButtonTapped(.init { dismissWindow(id: $0) }))
                }
            } label: {
                Text("checkRunnerGallery", bundle: .module)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            Toggle(isOn: Binding<Bool>(
                get: { store.suppressesNotifications },
                asyncSet: { await store.send(.suppressNotificationsToggleSwitched($0)) }
            )) {
                Text("doNotNotifyAgain", bundle: .module)
            }
            .toggleStyle(.checkbox)
        }
        .padding(24)
        .frame(width: 420)
        .task {
            await store.send(.viewAppeared(String(describing: Self.self)))
        }
        .onDisappear {
            Task {
                await store.send(.viewDisappeared)
            }
        }
    }
}

extension RunnerAnnouncementNotice: ObservableObject {}
