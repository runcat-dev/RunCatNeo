/*
 ProcessInfo+Extension.swift
 DataSource

 Created by Takuto Nakamura on 2026/05/05.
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

import Foundation

extension ProcessInfo {
    static var needsResetUserDefaults: Bool {
#if DEBUG
        Self.processInfo.environment["RESET_USER_DEFAULTS"] == "YES"
#else
        false
#endif
    }

    static var needsShowAllData: Bool {
#if DEBUG
        Self.processInfo.environment["SHOW_ALL_DATA"] == "YES"
#else
        false
#endif
    }

    public static var needsDirectDistribution: Bool {
#if DEBUG
        Self.processInfo.environment["DIRECT_DISTRIBUTION"] == "YES"
#else
        false
#endif
    }

    public static var treatsAllRunnersAsNew: Bool {
#if DEBUG
        Self.processInfo.environment["TREAT_ALL_RUNNERS_AS_NEW"] == "YES"
#else
        false
#endif
    }

    public static var isPreview: Bool {
#if DEBUG
        Self.processInfo.environment["IS_PREVIEW"] == "YES"
#else
        false
#endif
    }

    public static var alwaysShowsOnboarding: Bool {
#if DEBUG
        Self.processInfo.environment["ALWAYS_SHOW_ONBOARDING"] == "YES"
#else
        false
#endif
    }
}
