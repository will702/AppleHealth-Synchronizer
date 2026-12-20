// Copyright 2025 Radim Simanek
// License: MIT

import Foundation

enum AnomalyDetector {

    static let windowDays = 28
    static let zThreshold = 2.5
    /// A baseline needs at least this many days in the window to be trusted.
    static let minimumBaselineDays = 10

    /// Flags days whose value deviates more than `zThreshold` standard
    /// deviations from the trailing `windowDays`-day baseline (the day itself
    /// excluded from its own baseline).
    static func findings(in metrics: [DailyMetric], maxResults: Int = 20) -> [AnomalyFinding] {
        var results: [AnomalyFinding] = []
        let types = Set(metrics.map(\.type))

        for type in types {
            let series = AnalyticsEngine.dailySeries(for: type, in: metrics)
            guard series.count >= minimumBaselineDays + 1 else { continue }

            let displayName = HealthKitHelper.supportedTypes[type]?.name ?? type

            for index in series.indices {
                let point = series[index]
                guard let windowStart = Calendar.current.date(byAdding: .day, value: -windowDays, to: point.date) else { continue }

                // Trailing window strictly before the candidate day.
                var baseline: [Double] = []
                var cursor = index - 1
                while cursor >= 0, series[cursor].date >= windowStart {
                    baseline.append(series[cursor].value)
                    cursor -= 1
                }
                guard baseline.count >= minimumBaselineDays else { continue }

                let mean = AnalyticsEngine.mean(baseline)
                let std = AnalyticsEngine.standardDeviation(baseline)
                guard std > 0 else { continue }

                let z = (point.value - mean) / std
                if abs(z) > zThreshold {
                    results.append(AnomalyFinding(
                        type: type,
                        displayName: displayName,
                        date: point.date,
                        value: point.value,
                        zScore: z
                    ))
                }
            }
        }

        return results
            .sorted { abs($0.zScore) > abs($1.zScore) }
            .prefix(maxResults)
            .map { $0 }
            .sorted { $0.date > $1.date }
    }
}
