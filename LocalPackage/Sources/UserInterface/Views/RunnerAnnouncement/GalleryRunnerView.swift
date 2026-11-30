/*
 GalleryRunnerView.swift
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

import DataSource
import Model
import SwiftUI

struct GalleryRunnerView: View {
    var runner: GalleryRunner
    var isAnimating: Bool

    var body: some View {
        HStack(spacing: 16) {
            Group {
                if isAnimating {
                    TimelineView(.periodic(from: .now, by: GalleryRunner.frameInterval)) { context in
                        frameView(runner.frameImage(at: context.date))
                    }
                } else {
                    frameView(runner.frameImages.first)
                }
            }
            .frame(width: 100, height: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: runner.displayName)
                    .fontWeight(.semibold)
                Text("by\(runner.author)", bundle: .module)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .truncationMode(.tail)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    @ContentBuilder
    private func frameView(_ frameImage: FrameImage?) -> some View {
        if let frameImage {
            Image(decorative: frameImage.cgImage, scale: 1.0)
                .renderingMode(runner.isTemplate ? .template : .original)
                .resizable()
                .scaledToFit()
        }
    }
}
