/*
 CustomMetricsCardView.swift
 UserInterface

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
import SwiftUI

struct CustomMetricsCardView: View {
    var snapshot: CustomMetricsSnapshot
    var symbolNSImage: NSImage?
    var isFailed: Bool
    var displayedDate: Date

    init(customMetricsBundle: CustomMetricsBundle, displayedDate: Date) {
        self.snapshot = customMetricsBundle.snapshot
        self.symbolNSImage = customMetricsBundle.symbolNSImage
        self.isFailed = customMetricsBundle.isFailed
        self.displayedDate = displayedDate
    }

    private var lastUpdatedDetail: String {
        if isFailed {
            String(localized: "failed", bundle: .module)
        } else {
            Date.AnchoredRelativeFormatStyle(anchor: snapshot.lastUpdatedDate, presentation: .named)
                .format(displayedDate)
        }
    }

    private var symbolImage: Image {
        if let symbolNSImage {
            Image(nsImage: symbolNSImage)
        } else {
            Image(systemName: snapshot.displaySymbol)
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            symbolImage
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: 24, height: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: snapshot.title)
                Group {
                    ForEach(snapshot.metrics.enumerated(), id: \.offset) { _, metric in
                        Text(metric.attributedString)
                            .font(.caption)
                            .help(metric.urlString)
                        if let barGraphValue = metric.barGraphValue {
                            BarGraphView(value: barGraphValue)
                        }
                        if let lineGraphValues = metric.lineGraphValues {
                            LineGraphView(values: lineGraphValues)
                        }
                    }
                    if isFailed {
                        WarningCaptionLabel {
                            Text("lastUpdated:\(lastUpdatedDetail)", bundle: .module)
                        }
                    } else {
                        Text("lastUpdated:\(lastUpdatedDetail)", bundle: .module)
                            .font(.caption)
                            .foregroundStyle(Color.secondary)
                    }
                }
                .padding(.leading, 12)
            }
        }
        .fixedSize()
        .padding(.leading, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(8)
        .background(.fill.quaternary, in: .rect(cornerRadius: 12))
    }
}
