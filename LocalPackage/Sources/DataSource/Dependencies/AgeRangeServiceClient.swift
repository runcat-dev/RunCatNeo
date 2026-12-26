/*
 AgeRangeServiceClient.swift
 DataSource

 Created by Takuto Nakamura on 2026/12/26.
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

import AppKit
import DeclaredAgeRange

public struct AgeRangeServiceClient: DependencyClient {
    public var isEligibleForAgeFeatures: @Sendable () async throws -> Bool
    public var isDeclaredAgeRangeRequired: @Sendable () async throws -> Bool
    public var requestAgeRange: @Sendable (Int, Int?, Int?, NSWindow) async throws -> AgeRangeService.Response

    public static let liveValue = Self(
        isEligibleForAgeFeatures: {
            guard #available(macOS 26.2, *) else { return false }
            return try await AgeRangeService.shared.isEligibleForAgeFeatures
        },
        isDeclaredAgeRangeRequired: {
            guard #available(macOS 26.4, *) else { return false }
            return try await AgeRangeService.shared.requiredRegulatoryFeatures.contains(.declaredAgeRangeRequired)
        },
        requestAgeRange: { try await AgeRangeService.shared.requestAgeRange(ageGates: $0, $1, $2, in: $3) }
    )

    public static let testValue = Self(
        isEligibleForAgeFeatures: { false },
        isDeclaredAgeRangeRequired: { false },
        requestAgeRange: { _, _, _, _ in .declinedSharing }
    )
}
