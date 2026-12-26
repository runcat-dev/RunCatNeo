/*
 AppDependencies.swift
 Model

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

import DataSource
import SwiftUI

public struct AppDependencies: Sendable {
    public var ageRangeServiceClient = AgeRangeServiceClient.liveValue
    public var appStateClient = AppStateClient.liveValue
    public var dataClient = DataClient.liveValue
    public var dateClient = DateClient.liveValue
    public var deviceModelClient = DeviceModelClient.liveValue
    public var fileManagerClient = FileManagerClient.liveValue
    public var fileWatcherClient = FileWatcherClient.liveValue
    public var loggingSystemClient = LoggingSystemClient.liveValue
    public var notificationCenterClient = NotificationCenterClient.liveValue
    public var nsAppClient = NSAppClient.liveValue
    public var nsWorkspaceClient = NSWorkspaceClient.liveValue
    public var smAppServiceClient = SMAppServiceClient.liveValue
    public var systemInfoObserverClient = SystemInfoObserverClient.liveValue
    public var urlClient = URLClient.liveValue
    public var urlSessionClient = URLSessionClient.liveValue
    public var userDefaultsClient = UserDefaultsClient.liveValue
    public var uuidClient = UUIDClient.liveValue

    static let shared = AppDependencies()
}

extension EnvironmentValues {
    @Entry public var appDependencies = AppDependencies.shared
}

extension AppDependencies {
    public static func testDependencies(
        ageRangeServiceClient: AgeRangeServiceClient = .testValue,
        appStateClient: AppStateClient = .testValue,
        dataClient: DataClient = .testValue,
        dateClient: DateClient = .testValue,
        deviceModelClient: DeviceModelClient = .testValue,
        fileManagerClient: FileManagerClient = .testValue,
        fileWatcherClient: FileWatcherClient = .testValue,
        loggingSystemClient: LoggingSystemClient = .testValue,
        notificationCenterClient: NotificationCenterClient = .testValue,
        nsAppClient: NSAppClient = .testValue,
        nsWorkspaceClient: NSWorkspaceClient = .testValue,
        smAppServiceClient: SMAppServiceClient = .testValue,
        systemInfoObserverClient: SystemInfoObserverClient = .testValue,
        urlClient: URLClient = .testValue,
        urlSessionClient: URLSessionClient = .testValue,
        userDefaultsClient: UserDefaultsClient = .testValue,
        uuidClient: UUIDClient = .testValue
    ) -> AppDependencies {
        AppDependencies(
            ageRangeServiceClient: ageRangeServiceClient,
            appStateClient: appStateClient,
            dataClient: dataClient,
            dateClient: dateClient,
            deviceModelClient: deviceModelClient,
            fileManagerClient: fileManagerClient,
            fileWatcherClient: fileWatcherClient,
            loggingSystemClient: loggingSystemClient,
            notificationCenterClient: notificationCenterClient,
            nsAppClient: nsAppClient,
            nsWorkspaceClient: nsWorkspaceClient,
            smAppServiceClient: smAppServiceClient,
            systemInfoObserverClient: systemInfoObserverClient,
            urlClient: urlClient,
            urlSessionClient: urlSessionClient,
            userDefaultsClient: userDefaultsClient,
            uuidClient: uuidClient
        )
    }
}
