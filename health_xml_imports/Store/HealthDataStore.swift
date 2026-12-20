// Copyright 2025 Radim Simanek
// License: MIT

import Foundation
import SwiftUI

/// Single source of truth for parsed and fetched health data, shared across
/// the Import, Analytics and Insights tabs.
@MainActor
final class HealthDataStore: ObservableObject {

    enum DataOrigin {
        case none
        case xml(fileName: String)
        case xmlAndHealthKit(fileName: String)
        case healthKit
    }

    // Raw data from the XML export (kept for the import flow).
    @Published private(set) var xmlRecords: [String: [HealthRecord]] = [:]
    @Published private(set) var xmlSleep: [SleepRecord] = []
    @Published private(set) var workouts: [WorkoutRecord] = []

    // Daily buckets fetched from HealthKit (already aggregated by the reader).
    @Published private(set) var healthKitMetrics: [DailyMetric] = []
    @Published private(set) var healthKitSleep: [SleepRecord] = []

    // Analytics products.
    @Published private(set) var dailyMetrics: [DailyMetric] = []
    @Published private(set) var digest: AnalyticsDigest?
    @Published private(set) var isComputing = false
    @Published private(set) var origin: DataOrigin = .none

    var hasData: Bool { !dailyMetrics.isEmpty || !sleepForAnalysis.isEmpty }

    /// HealthKit sleep replaces XML sleep when fetched, because nights would
    /// double-count if the export was already imported back into HealthKit.
    var sleepForAnalysis: [SleepRecord] {
        healthKitSleep.isEmpty ? xmlSleep : healthKitSleep
    }

    private var xmlFileName: String?
    private var computeTask: Task<Void, Never>?

    // MARK: - Mutations

    func setParsedData(records: [String: [HealthRecord]], sleep: [SleepRecord], workouts: [WorkoutRecord], fileName: String) {
        xmlRecords = records
        xmlSleep = sleep
        self.workouts = workouts
        xmlFileName = fileName
        recompute()
    }

    func setHealthKitData(metrics: [DailyMetric], sleep: [SleepRecord]) {
        healthKitMetrics = metrics
        healthKitSleep = sleep
        recompute()
    }

    func clearXMLData() {
        xmlRecords = [:]
        xmlSleep = []
        workouts = []
        xmlFileName = nil
        recompute()
    }

    // MARK: - Analytics pipeline

    private func recompute() {
        switch (xmlFileName, healthKitMetrics.isEmpty) {
        case (nil, true): origin = .none
        case (nil, false): origin = .healthKit
        case (let name?, true): origin = .xml(fileName: name)
        case (let name?, false): origin = .xmlAndHealthKit(fileName: name)
        }

        computeTask?.cancel()
        isComputing = true

        let records = xmlRecords
        let sleep = sleepForAnalysis
        let workouts = workouts
        let hkMetrics = healthKitMetrics
        let totalCount = records.values.reduce(0) { $0 + $1.count } + sleep.count

        computeTask = Task {
            // Heavy lifting off the main actor.
            let (merged, digest) = await Task.detached(priority: .userInitiated) {
                let xmlMetrics = AnalyticsEngine.dailyMetrics(from: records)
                let merged = AnalyticsEngine.merge(xml: xmlMetrics, healthKit: hkMetrics)
                let digest = AnalyticsEngine.makeDigest(
                    metrics: merged,
                    sleep: sleep,
                    workouts: workouts,
                    totalRecordCount: totalCount
                )
                return (merged, digest)
            }.value

            guard !Task.isCancelled else { return }
            self.dailyMetrics = merged
            self.digest = digest.isEmpty ? nil : digest
            self.isComputing = false
        }
    }
}
