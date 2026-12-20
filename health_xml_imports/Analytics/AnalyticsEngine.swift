// Copyright 2025 Radim Simanek
// License: MIT

import Foundation

/// Pure-Swift analytics over daily metric buckets. All functions are
/// deterministic and side-effect free so they can run on any queue.
enum AnalyticsEngine {

    // MARK: - Bucketing

    /// Collapses raw samples into one bucket per (day, type).
    static func dailyMetrics(from records: [String: [HealthRecord]], calendar: Calendar = .current) -> [DailyMetric] {
        var buckets: [String: (sum: Double, min: Double, max: Double, count: Int)] = [:]
        var bucketDay: [String: Date] = [:]

        for (type, typeRecords) in records {
            for record in typeRecords {
                guard let value = record.value else { continue }
                let day = calendar.startOfDay(for: record.startDate)
                let key = "\(type)|\(day.timeIntervalSince1970)"

                if var bucket = buckets[key] {
                    bucket.sum += value
                    bucket.min = Swift.min(bucket.min, value)
                    bucket.max = Swift.max(bucket.max, value)
                    bucket.count += 1
                    buckets[key] = bucket
                } else {
                    buckets[key] = (sum: value, min: value, max: value, count: 1)
                    bucketDay[key] = day
                }
            }
        }

        return buckets.map { key, bucket in
            let type = String(key.split(separator: "|")[0])
            return DailyMetric(
                day: bucketDay[key] ?? Date(),
                type: type,
                sum: bucket.sum,
                average: bucket.sum / Double(bucket.count),
                minValue: bucket.min,
                maxValue: bucket.max,
                count: bucket.count
            )
        }
        .sorted { $0.day < $1.day }
    }

    /// Merges XML- and HealthKit-derived buckets; HealthKit wins on conflicts
    /// since it is the authoritative store.
    static func merge(xml: [DailyMetric], healthKit: [DailyMetric]) -> [DailyMetric] {
        guard !healthKit.isEmpty else { return xml }
        var byKey: [String: DailyMetric] = [:]
        for metric in xml {
            byKey["\(metric.type)|\(metric.day.timeIntervalSince1970)"] = metric
        }
        for metric in healthKit {
            byKey["\(metric.type)|\(metric.day.timeIntervalSince1970)"] = metric
        }
        return byKey.values.sorted { $0.day < $1.day }
    }

    /// The daily value used for trends, stats, correlations and anomalies.
    static func dailyValue(of metric: DailyMetric) -> Double {
        switch HealthKitHelper.aggregation(for: metric.type) {
        case .sum: return metric.sum
        case .average: return metric.average
        }
    }

    /// Day-indexed series for one metric type, sorted by date.
    static func dailySeries(for type: String, in metrics: [DailyMetric]) -> [TrendPoint] {
        metrics
            .filter { $0.type == type }
            .map { TrendPoint(date: $0.day, value: dailyValue(of: $0)) }
            .sorted { $0.date < $1.date }
    }

    /// Re-buckets a daily series into weekly or monthly points (averaging days).
    static func rebucket(_ series: [TrendPoint], by component: Calendar.Component, calendar: Calendar = .current) -> [TrendPoint] {
        var groups: [Date: (sum: Double, count: Int)] = [:]
        for point in series {
            guard let interval = calendar.dateInterval(of: component, for: point.date) else { continue }
            let key = interval.start
            var group = groups[key] ?? (0, 0)
            group.sum += point.value
            group.count += 1
            groups[key] = group
        }
        return groups
            .map { TrendPoint(date: $0.key, value: $0.value.sum / Double($0.value.count)) }
            .sorted { $0.date < $1.date }
    }

    // MARK: - Statistics

    static func mean(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        return values.reduce(0, +) / Double(values.count)
    }

    static func standardDeviation(_ values: [Double]) -> Double {
        guard values.count > 1 else { return 0 }
        let m = mean(values)
        let variance = values.reduce(0) { $0 + ($1 - m) * ($1 - m) } / Double(values.count - 1)
        return variance.squareRoot()
    }

    /// Linear-interpolated percentile, p in 0...100.
    static func percentile(_ values: [Double], _ p: Double) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        guard sorted.count > 1 else { return sorted[0] }
        let rank = p / 100 * Double(sorted.count - 1)
        let lower = Int(rank.rounded(.down))
        let upper = Int(rank.rounded(.up))
        let fraction = rank - Double(lower)
        return sorted[lower] + (sorted[upper] - sorted[lower]) * fraction
    }

    static func stats(for type: String, in metrics: [DailyMetric], calendar: Calendar = .current, now: Date = Date()) -> MetricStats? {
        let series = dailySeries(for: type, in: metrics)
        guard !series.isEmpty else { return nil }
        let values = series.map(\.value)

        // Week-over-week: latest 7 calendar days with data vs the 7 before,
        // anchored on the most recent data point rather than the wall clock so
        // historical exports still produce a meaningful delta.
        var weekOverWeek: Double? = nil
        if let lastDate = series.last?.date,
           let weekAgo = calendar.date(byAdding: .day, value: -7, to: lastDate),
           let twoWeeksAgo = calendar.date(byAdding: .day, value: -14, to: lastDate) {
            let recent = series.filter { $0.date > weekAgo }.map(\.value)
            let prior = series.filter { $0.date > twoWeeksAgo && $0.date <= weekAgo }.map(\.value)
            if recent.count >= 3, prior.count >= 3, mean(prior) != 0 {
                weekOverWeek = (mean(recent) - mean(prior)) / abs(mean(prior))
            }
        }

        let info = HealthKitHelper.supportedTypes[type]
        return MetricStats(
            type: type,
            displayName: info?.name ?? type,
            unitLabel: HealthKitHelper.unitLabel(for: type),
            mean: mean(values),
            median: percentile(values, 50),
            minValue: values.min() ?? 0,
            maxValue: values.max() ?? 0,
            p25: percentile(values, 25),
            p75: percentile(values, 75),
            dayCount: series.count,
            weekOverWeekChange: weekOverWeek,
            latestValue: series.last?.value,
            latestDate: series.last?.date
        )
    }

    // MARK: - Digest

    static func makeDigest(
        metrics: [DailyMetric],
        sleep: [SleepRecord],
        workouts: [WorkoutRecord],
        totalRecordCount: Int,
        calendar: Calendar = .current
    ) -> AnalyticsDigest {
        let types = Set(metrics.map(\.type))
        let allStats = types
            .compactMap { stats(for: $0, in: metrics, calendar: calendar) }
            .sorted { $0.dayCount > $1.dayCount }

        let correlations = CorrelationAnalyzer.findings(in: metrics)
        let anomalies = AnomalyDetector.findings(in: metrics)
        let sleepSummary = SleepAnalyzer.summarize(sleep, calendar: calendar)
        let facts = FunFacts.compute(metrics: metrics, workouts: workouts, calendar: calendar)

        let days = metrics.map(\.day)
        return AnalyticsDigest(
            generatedAt: Date(),
            startDate: days.min(),
            endDate: days.max(),
            totalRecordCount: totalRecordCount,
            stats: allStats,
            correlations: correlations,
            anomalies: anomalies,
            sleep: sleepSummary,
            funFacts: facts
        )
    }
}
