/*
 CustomMetricsService.swift
 Model

 Created by Takuto Nakamura on 2026/06/06.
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
import ImageIO
import UniformTypeIdentifiers

struct CustomMetricsService {
    private let appStateClient: AppStateClient
    private let dataClient: DataClient
    private let dateClient: DateClient
    private let fileWatcherClient: FileWatcherClient
    private let urlClient: URLClient
    private let uuidClient: UUIDClient
    private let applicationSupportRepository: ApplicationSupportRepository
    private let userDefaultsRepository: UserDefaultsRepository

    private var snapshotDecoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    public init(_ appDependencies: AppDependencies) {
        self.appStateClient = appDependencies.appStateClient
        self.dataClient = appDependencies.dataClient
        self.dateClient = appDependencies.dateClient
        self.fileWatcherClient = appDependencies.fileWatcherClient
        self.urlClient = appDependencies.urlClient
        self.uuidClient = appDependencies.uuidClient
        self.applicationSupportRepository = .init(appDependencies.dataClient, appDependencies.fileManagerClient)
        self.userDefaultsRepository = .init(appDependencies.userDefaultsClient)
    }

    func makeSource(of url: URL) throws -> (source: CustomMetricsSource, snapshot: CustomMetricsSnapshot) {
        guard urlClient.startAccessingSecurityScopedResource(url) else {
            throw RCNError.customMetrics(.fileUnreadable)
        }
        defer {
            urlClient.stopAccessingSecurityScopedResource(url)
        }
        guard let data = try? dataClient.read(url) else {
            throw RCNError.customMetrics(.fileUnreadable)
        }
        guard let snapshot = try? snapshotDecoder.decode(CustomMetricsSnapshot.self, from: data) else {
            throw RCNError.customMetrics(.invalidFormat)
        }
        let bookmark = try urlClient.bookmarkData(url, .withSecurityScope)
        let source = CustomMetricsSource(
            id: uuidClient.create(),
            displayName: snapshot.title,
            symbol: snapshot.symbol,
            fileURL: url,
            bookmark: bookmark,
            createdAt: dateClient.now()
        )
        return (source, snapshot)
    }

    func loadSymbolImageData(of url: URL) throws -> Data {
        guard urlClient.startAccessingSecurityScopedResource(url) else {
            throw RCNError.customMetrics(.fileUnreadable)
        }
        defer {
            urlClient.stopAccessingSecurityScopedResource(url)
        }
        guard let data = try? dataClient.read(url) else {
            throw RCNError.customMetrics(.fileUnreadable)
        }
        guard Self.isValidSymbolImage(data) else {
            throw RCNError.customMetrics(.invalidSymbolImage)
        }
        return data
    }

    func add(source: CustomMetricsSource, symbolImageData: Data?) throws {
        if let symbolImageData {
            do {
                try applicationSupportRepository.saveData(
                    directory: SymbolImage.directory(of: source.id),
                    fileName: SymbolImage.fileName,
                    fileType: .png,
                    data: symbolImageData
                )
            } catch {
                throw RCNError.customMetrics(.savingFailed)
            }
        }
        var sources = userDefaultsRepository.customMetricsConfiguration.sources
        sources.append(source)
        save(sources: sources)
    }

    func savedSymbolImageData(of id: UUID) -> Data? {
        applicationSupportRepository.loadData(
            directory: SymbolImage.directory(of: id),
            fileName: SymbolImage.fileName,
            fileType: .png
        )
    }

    func update(source: CustomMetricsSource, symbolImageData: Data?) throws {
        var sources = userDefaultsRepository.customMetricsConfiguration.sources
        guard let index = sources.firstIndex(where: { $0.id == source.id }) else {
            throw RCNError.customMetrics(.savingFailed)
        }
        let directory = SymbolImage.directory(of: source.id)
        if let symbolImageData {
            do {
                try applicationSupportRepository.saveData(
                    directory: directory,
                    fileName: SymbolImage.fileName,
                    fileType: .png,
                    data: symbolImageData
                )
            } catch {
                throw RCNError.customMetrics(.savingFailed)
            }
        } else {
            applicationSupportRepository.delete(directory: directory)
        }
        sources[index] = source
        save(sources: sources, restartingObserverOf: source.id)
        appStateClient.send(\.metrics, default: .init()) { metrics in
            if let index = metrics.customMetricsBundles.firstIndex(where: { $0.id == source.id }) {
                metrics.customMetricsBundles[index].symbolImageData = symbolImageData
            }
        }
    }

    func removeSource(of id: UUID) {
        var metricsBarConfiguration = userDefaultsRepository.metricsBarConfiguration
        metricsBarConfiguration.visibleCustomMetricsSourceIDs.remove(id)
        userDefaultsRepository.metricsBarConfiguration = metricsBarConfiguration
        var sources = userDefaultsRepository.customMetricsConfiguration.sources
        sources.removeAll { $0.id == id }
        save(sources: sources)
        applicationSupportRepository.delete(directory: SymbolImage.directory(of: id))
    }

    func moveSources(fromOffsets source: IndexSet, toOffset destination: Int) {
        var sources = userDefaultsRepository.customMetricsConfiguration.sources
        sources.moveSubranges(RangeSet(source.rangeView), to: destination)
        save(sources: sources)
    }

    func perform(action: (_ securityScopedURL: URL) -> Void, for source: CustomMetricsSource) throws {
        let (isStale, url) = try urlClient.create(source.bookmark, .withSecurityScope)
        if isStale, let refreshed = try? urlClient.bookmarkData(url, .withSecurityScope) {
            persistRefreshedBookmark(refreshed, replacing: source.bookmark, for: source.id)
        }
        guard urlClient.startAccessingSecurityScopedResource(url) else {
            throw RCNError.customMetrics(.fileUnreadable)
        }
        defer {
            urlClient.stopAccessingSecurityScopedResource(url)
        }
        action(url)
    }

    func stopMonitoring() {
        appStateClient.withLock {
            $0.customMetricsReconcileObserver?.cancel()
            $0.customMetricsReconcileObserver = nil
            $0.customMetricsObservers.values.forEach { $0.cancel() }
            $0.customMetricsObservers.removeAll()
        }
        appStateClient.send(\.metrics, default: .init()) { metrics in
            metrics.customMetricsBundles.removeAll()
        }
    }

    func startMonitoring() {
        let savedSources = userDefaultsRepository.customMetricsConfiguration.sources
        appStateClient.withLock { appState in
            if appState.customMetricsSources.latestValue == nil {
                appState.customMetricsSources.send(savedSources)
            }
            reconcile(&appState)
            if appState.customMetricsReconcileObserver == nil {
                appState.customMetricsReconcileObserver = makeReconcileObserver()
            }
        }
    }

    private func makeReconcileObserver() -> Task<Void, Never> {
        Task {
            let stream = appStateClient.withLock(\.customMetricsSources.stream)
            for await _ in stream {
                appStateClient.withLock { appState in
                    guard !Task.isCancelled else { return }
                    reconcile(&appState)
                }
            }
        }
    }

    private func reconcile(_ appState: inout AppState) {
        let sources = appState.customMetricsSources.latestValue ?? []
        let staleIDs = Set(appState.customMetricsObservers.keys).subtracting(sources.map(\.id))
        staleIDs.forEach {
            appState.customMetricsObservers.removeValue(forKey: $0)?.cancel()
        }
        for source in sources where appState.customMetricsObservers[source.id] == nil {
            appState.customMetricsObservers[source.id] = makeObserver(for: source)
        }
        updateBundles(in: &appState) { _ in }
    }

    private func updateBundles(in appState: inout AppState, _ transform: (inout [CustomMetricsBundle]) -> Void) {
        var metrics = appState.metrics.latestValue ?? .init()
        transform(&metrics.customMetricsBundles)
        metrics.customMetricsBundles = Self.sortedBySourceOrder(
            metrics.customMetricsBundles,
            sources: appState.customMetricsSources.latestValue ?? []
        )
        appState.metrics.send(metrics)
    }

    private func emitFailure(for source: CustomMetricsSource, symbolImageData: Data?) {
        appStateClient.withLock { appState in
            guard !Task.isCancelled else { return }
            updateBundles(in: &appState) { bundles in
                if let index = bundles.firstIndex(where: { $0.id == source.id }) {
                    bundles[index].isFailed = true
                } else {
                    bundles.append(CustomMetricsBundle(
                        id: source.id,
                        snapshot: CustomMetricsSnapshot(
                            title: source.displayName,
                            symbol: source.symbol,
                            lastUpdatedDate: source.createdAt
                        ),
                        symbolImageData: symbolImageData,
                        isFailed: true
                    ))
                }
            }
        }
    }

    private func emitSuccess(snapshot: CustomMetricsSnapshot, for source: CustomMetricsSource, symbolImageData: Data?) {
        appStateClient.withLock { appState in
            guard !Task.isCancelled else { return }
            updateBundles(in: &appState) { bundles in
                if let index = bundles.firstIndex(where: { $0.id == source.id }) {
                    bundles[index].snapshot = snapshot
                    bundles[index].isFailed = false
                } else {
                    bundles.append(CustomMetricsBundle(
                        id: source.id,
                        snapshot: snapshot,
                        symbolImageData: symbolImageData,
                        isFailed: false
                    ))
                }
            }
        }
    }

    private static func sortedBySourceOrder(
        _ bundles: [CustomMetricsBundle],
        sources: [CustomMetricsSource]
    ) -> [CustomMetricsBundle] {
        sources.compactMap { source in
            bundles.first { $0.id == source.id }
        }
    }

    private func makeObserver(for source: CustomMetricsSource) -> Task<Void, Never> {
        Task {
            let symbolImageData = savedSymbolImageData(of: source.id)
            var currentBookmark = source.bookmark
            while !Task.isCancelled {
                do {
                    let (isStale, url) = try urlClient.create(currentBookmark, .withSecurityScope)
                    if isStale, let refreshed = try? urlClient.bookmarkData(url, .withSecurityScope) {
                        await MainActor.run { [currentBookmark] in
                            persistRefreshedBookmark(refreshed, replacing: currentBookmark, for: source.id)
                        }
                        currentBookmark = refreshed
                    }
                    guard urlClient.startAccessingSecurityScopedResource(url) else {
                        emitFailure(for: source, symbolImageData: symbolImageData)
                        try await Task.sleep(for: .seconds(5))
                        continue
                    }
                    defer {
                        urlClient.stopAccessingSecurityScopedResource(url)
                    }
                    loadSnapshot(from: url, for: source, symbolImageData: symbolImageData)
                    let watchStream = fileWatcherClient.watch(url)
                    for await _ in watchStream {
                        if Task.isCancelled { break }
                        loadSnapshot(from: url, for: source, symbolImageData: symbolImageData)
                    }
                    try? await Task.sleep(for: .milliseconds(200))
                } catch is CancellationError {
                    return
                } catch {
                    emitFailure(for: source, symbolImageData: symbolImageData)
                    try? await Task.sleep(for: .seconds(5))
                }
            }
        }
    }

    private func loadSnapshot(from url: URL, for source: CustomMetricsSource, symbolImageData: Data?) {
        do {
            let data = try dataClient.read(url)
            let snapshot = try snapshotDecoder.decode(CustomMetricsSnapshot.self, from: data)
            emitSuccess(snapshot: snapshot, for: source, symbolImageData: symbolImageData)
        } catch {
            emitFailure(for: source, symbolImageData: symbolImageData)
        }
    }

    private static func isValidSymbolImage(_ data: Data) -> Bool {
        guard let imageSource = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetType(imageSource) as String? == UTType.png.identifier,
              let properties = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [CFString: Any],
              let pixelWidth = properties[kCGImagePropertyPixelWidth] as? Int,
              let pixelHeight = properties[kCGImagePropertyPixelHeight] as? Int,
              let hasAlpha = properties[kCGImagePropertyHasAlpha] as? Bool else {
            return false
        }
        return pixelWidth == SymbolImage.pixelSize && pixelHeight == SymbolImage.pixelSize && hasAlpha
    }

    private func persistRefreshedBookmark(_ bookmark: Data, replacing staleBookmark: Data, for sourceID: UUID) {
        var sources = userDefaultsRepository.customMetricsConfiguration.sources
        guard let index = sources.firstIndex(where: { $0.id == sourceID }),
              sources[index].bookmark == staleBookmark else {
            return
        }
        sources[index].bookmark = bookmark
        save(sources: sources)
    }

    private func save(sources: [CustomMetricsSource], restartingObserverOf sourceID: UUID? = nil) {
        userDefaultsRepository.customMetricsConfiguration = CustomMetricsConfiguration(sources: sources)
        appStateClient.withLock { appState in
            if let sourceID {
                appState.customMetricsObservers.removeValue(forKey: sourceID)?.cancel()
            }
            appState.customMetricsSources.send(sources)
        }
    }
}
