/*
 GalleryRunner.swift
 DataSource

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

public struct GalleryRunner: Sendable, Equatable, Identifiable {
    public static let maxAnnouncementCount = 5
    public static let frameInterval = 0.1

    public var id: String
    public var displayName: String
    public var author: String
    public var isTemplate: Bool
    public var frameImages: [FrameImage]

    public init(
        id: String,
        displayName: String,
        author: String,
        isTemplate: Bool,
        frameImages: [FrameImage]
    ) {
        self.id = id
        self.displayName = displayName
        self.author = author
        self.isTemplate = isTemplate
        self.frameImages = frameImages
    }
}
