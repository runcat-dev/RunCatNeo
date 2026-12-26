/*
 AgeAssuranceService.swift
 Model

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
import DataSource

struct AgeAssuranceService {
    private let ageRangeServiceClient: AgeRangeServiceClient
    private let appStateClient: AppStateClient
    private let userDefaultsRepository: UserDefaultsRepository

    init(_ appDependencies: AppDependencies) {
        self.ageRangeServiceClient = appDependencies.ageRangeServiceClient
        self.appStateClient = appDependencies.appStateClient
        self.userDefaultsRepository = .init(appDependencies.userDefaultsClient)
    }

    func requestAgeRangeIfNeeded(in window: NSWindow) async throws {
        guard !appStateClient.withLock(\.isDirectDistribution),
              !userDefaultsRepository.hasRequestedAgeRange,
              try await ageRangeServiceClient.isEligibleForAgeFeatures(),
              try await ageRangeServiceClient.isDeclaredAgeRangeRequired() else {
            return
        }
        _ = try await ageRangeServiceClient.requestAgeRange(13, 16, 18, window)
        userDefaultsRepository.hasRequestedAgeRange = true
    }
}
