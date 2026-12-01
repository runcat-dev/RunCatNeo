/*
 GalleryRunner+Extension.swift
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

extension GalleryRunner {
    public func frameImage(at date: Date) -> FrameImage? {
        guard !frameImages.isEmpty else { return nil }
        let frameNumber = Int((date.timeIntervalSinceReferenceDate / Self.frameInterval).rounded())
        return frameImages[frameNumber % frameImages.count]
    }
}
