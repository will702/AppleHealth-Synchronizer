// Copyright 2025 Radim Simanek
// License: MIT
// Enhanced Apple Health XML Importer

import SwiftUI

@main
struct HealthImporterApp: App {
    @StateObject private var store = HealthDataStore()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .tint(Theme.teal)
        }
    }
}

struct RootView: View {
    var body: some View {
        TabView {
            ImportView()
                .tabItem {
                    Label("Import", systemImage: "square.and.arrow.down")
                }

            AnalyticsView()
                .tabItem {
                    Label("Analytics", systemImage: "chart.xyaxis.line")
                }

            InsightsView()
                .tabItem {
                    Label("Insights", systemImage: "sparkles")
                }
        }
    }
}
