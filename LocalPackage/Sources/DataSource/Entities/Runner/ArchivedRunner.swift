/*
 ArchivedRunner.swift
 DataSource

 Created by Takuto Nakamura on 2026/11/28.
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

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

public struct ArchivedRunner: Sendable {
    public static let maxFileSize = 16 * 1024 * 1024
    public static let maxEntryCount = 64
    public static let maxEntrySize = 512 * 1024
    public static let metadataEntryName = "metadata.json"

    public var runnerName: String
    public var author: String
    public var isTemplate: Bool
    public var cgImages: [CGImage]

    public init(data: Data, languageCode: String?) throws(RCNError) {
        guard data.count <= Self.maxFileSize else {
            throw .customRunner(.invalidRunnerArchive)
        }
        var entries = try ZIPReader(bytes: [UInt8](data)).entries()
        guard let metadataData = entries.removeValue(forKey: Self.metadataEntryName),
              let metadata = try? JSONDecoder().decode(RunnerMetadata.self, from: metadataData),
              let runnerName = languageCode.flatMap({ metadata.displayName[$0] }) ?? metadata.displayName["en"] else {
            throw .customRunner(.invalidRunnerArchive)
        }
        self.runnerName = runnerName
        author = metadata.author
        isTemplate = metadata.type.isTemplate
        cgImages = try Self.sortedFrameDataList(in: entries).map(Self.decodeFrame(from:))
    }

    private static func sortedFrameDataList(in frameEntries: [String: Data]) throws(RCNError) -> [Data] {
        guard !frameEntries.isEmpty,
              frameEntries.keys.allSatisfy({ $0.wholeMatch(of: #/frames/[^/]+\.png/#) != nil }) else {
            throw .customRunner(.invalidRunnerArchive)
        }
        guard frameEntries.count <= FrameImage.maxCount else {
            throw .customRunner(.frameLimitExceeded)
        }
        return frameEntries
            .sorted { $0.key.localizedStandardCompare($1.key) == .orderedAscending }
            .map(\.value)
    }

    private static func decodeFrame(from data: Data) throws(RCNError) -> CGImage {
        guard let imageSource = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetType(imageSource) as String? == UTType.png.identifier,
              let cgImage = CGImageSourceCreateImageAtIndex(imageSource, 0, nil),
              cgImage.height == FrameImage.height,
              FrameImage.widthRange.contains(cgImage.width) else {
            throw .customRunner(.invalidFrameImage)
        }
        return cgImage
    }
}
