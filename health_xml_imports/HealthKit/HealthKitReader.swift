// Copyright 2025 Radim Simanek
// License: MIT

import Foundation
import HealthKit

/// Reads daily aggregates back from HealthKit. Authorization is requested
/// lazily, only when the user explicitly asks to refresh from HealthKit.
final class HealthKitReader {
    static let shared = HealthKitReader()
    private let healthStore = HKHealthStore()

    /// How far back to fetch when reading from HealthKit.
    static let lookbackYears = 2

    struct FetchResult {
        let metrics: [DailyMetric]
        let sleep: [SleepRecord]
    }

    enum ReaderError: LocalizedError {
        case healthDataUnavailable

        var errorDescription: String? {
            switch self {
            case .healthDataUnavailable:
                return "Health data is not available on this device."
            }
        }
    }

    private var quantityTypesToRead: [HKQuantityType] {
        HealthKitHelper.supportedTypes.keys
            .filter { $0.starts(with: "HKQuantityTypeIdentifier") }
            .compactMap { HKObjectType.quantityType(forIdentifier: HKQuantityTypeIdentifier(rawValue: $0)) }
    }

    func requestReadAuthorization() async throws {
        guard HKHealthStore.isHealthDataAvailable() else {
            throw ReaderError.healthDataUnavailable
        }

        var readTypes = Set<HKObjectType>(quantityTypesToRead)
        if let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) {
            readTypes.insert(sleepType)
        }

        try await healthStore.requestAuthorization(toShare: [], read: readTypes)
    }

    func fetchDailyData() async throws -> FetchResult {
        try await requestReadAuthorization()

        let calendar = Calendar.current
        let endDate = Date()
        let startDate = calendar.date(byAdding: .year, value: -Self.lookbackYears, to: endDate)!
        let anchor = calendar.startOfDay(for: startDate)

        var allMetrics: [DailyMetric] = []
        for quantityType in quantityTypesToRead {
            let identifier = quantityType.identifier
            let metrics = try await fetchDailyStatistics(
                for: quantityType,
                identifier: identifier,
                anchor: anchor,
                start: startDate,
                end: endDate
            )
            allMetrics.append(contentsOf: metrics)
        }

        let sleep = try await fetchSleepSamples(start: startDate, end: endDate)
        return FetchResult(metrics: allMetrics.sorted { $0.day < $1.day }, sleep: sleep)
    }

    private func fetchDailyStatistics(
        for quantityType: HKQuantityType,
        identifier: String,
        anchor: Date,
        start: Date,
        end: Date
    ) async throws -> [DailyMetric] {
        let aggregation = HealthKitHelper.aggregation(for: identifier)
        let options: HKStatisticsOptions = aggregation == .sum
            ? .cumulativeSum
            : [.discreteAverage, .discreteMin, .discreteMax]

        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let unit = HealthKitHelper.unit(for: identifier)

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsCollectionQuery(
                quantityType: quantityType,
                quantitySamplePredicate: predicate,
                options: options,
                anchorDate: anchor,
                intervalComponents: DateComponents(day: 1)
            )

            query.initialResultsHandler = { _, collection, error in
                if let error {
                    // "No data" style errors for individual types shouldn't
                    // fail the whole refresh.
                    if (error as NSError).domain == HKErrorDomain {
                        continuation.resume(returning: [])
                    } else {
                        continuation.resume(throwing: error)
                    }
                    return
                }

                guard let collection else {
                    continuation.resume(returning: [])
                    return
                }

                var metrics: [DailyMetric] = []
                collection.enumerateStatistics(from: start, to: end) { statistics, _ in
                    switch aggregation {
                    case .sum:
                        guard let sum = statistics.sumQuantity()?.doubleValue(for: unit), sum > 0 else { return }
                        metrics.append(DailyMetric(
                            day: statistics.startDate,
                            type: identifier,
                            sum: sum,
                            average: sum,
                            minValue: sum,
                            maxValue: sum,
                            count: 1
                        ))
                    case .average:
                        guard let avg = statistics.averageQuantity()?.doubleValue(for: unit) else { return }
                        let minValue = statistics.minimumQuantity()?.doubleValue(for: unit) ?? avg
                        let maxValue = statistics.maximumQuantity()?.doubleValue(for: unit) ?? avg
                        metrics.append(DailyMetric(
                            day: statistics.startDate,
                            type: identifier,
                            sum: avg,
                            average: avg,
                            minValue: minValue,
                            maxValue: maxValue,
                            count: 1
                        ))
                    }
                }
                continuation.resume(returning: metrics)
            }

            healthStore.execute(query)
        }
    }

    private func fetchSleepSamples(start: Date, end: Date) async throws -> [SleepRecord] {
        guard let sleepType = HKObjectType.categoryType(forIdentifier: .sleepAnalysis) else { return [] }

        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: true)

        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: sleepType,
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: [sort]
            ) { _, samples, error in
                if let error {
                    if (error as NSError).domain == HKErrorDomain {
                        continuation.resume(returning: [])
                    } else {
                        continuation.resume(throwing: error)
                    }
                    return
                }

                let records = (samples as? [HKCategorySample] ?? []).compactMap { sample -> SleepRecord? in
                    guard let value = HKCategoryValueSleepAnalysis(rawValue: sample.value) else { return nil }
                    return SleepRecord(
                        startDate: sample.startDate,
                        endDate: sample.endDate,
                        value: value,
                        sourceName: sample.sourceRevision.source.name
                    )
                }
                continuation.resume(returning: records)
            }

            healthStore.execute(query)
        }
    }
}
