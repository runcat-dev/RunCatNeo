/*
 WarningCaptionLabel.swift
 UserInterface

 Created by Takuto Nakamura on 2026/11/29.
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

import SwiftUI

struct WarningCaptionLabel<Title>: View where Title : View {
    var title: Title

    init(@ContentBuilder title: () -> Title) {
        self.title = title()
    }

    var body: some View {
        Label {
            title
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
                .symbolRenderingMode(.palette)
                .foregroundStyle(Color.black, Color.yellow)
        }
        .labelIconToTitleSpacing(2)
        .font(.caption)
    }
}
