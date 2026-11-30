/*
 AnnouncedRunnerView.swift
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

struct AnnouncedRunnerView: View {
    @StateObject var store: AnnouncedRunnerPreview

    var body: some View {
        HStack(spacing: 16) {
            Group {
                if let currentFrame = store.currentFrame {
                    Image(decorative: currentFrame.cgImage, scale: 1.0)
                        .renderingMode(store.runner.isTemplate ? .template : .original)
                        .resizable()
                        .scaledToFit()
                } else {
                    Color.clear
                }
            }
            .frame(width: 100, height: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: store.runner.displayName)
                    .fontWeight(.semibold)
                if let author = store.runner.author {
                    Text("by\(author)", bundle: .module)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .task {
            await store.send(.viewAppeared)
        }
        .onDisappear {
            Task {
                await store.send(.viewDisappeared)
            }
        }
    }
}

extension AnnouncedRunnerPreview: ObservableObject {}
