// Copyright 2025 Radim Simanek
// License: MIT

import Foundation
import HealthKit

// MARK: - Raw Records

struct HealthRecord {
    let type: String
    let value: Double?
    let unit: String?
    let startDate: Date
    let endDate: Date
    let sourceName: String?
    let metadata: [String: String]
}

struct SleepRecord {
    let startDate: Date
    let endDate: Date
    let value: HKCategoryValueSleepAnalysis
    let sourceName: String?
}

struct WorkoutRecord {
    let activityType: HKWorkoutActivityType
    let startDate: Date
    let endDate: Date
    let duration: TimeInterval
    let totalEnergyBurned: Double?
    let totalDistance: Double?
    let sourceName: String?
}

// MARK: - Analytics Models

/// How daily values for a metric are derived from raw samples.
enum MetricAggregation {
    /// Daily value is the sum of all samples that day (steps, distance, energy...).
    case sum
    /// Daily value is the average of all samples that day (heart rate, weight...).
    case average
}

/// One day's aggregate for a single metric type.
struct DailyMetric {
    let day: Date
    let type: String
    let sum: Double
    let average: Double
    let minValue: Double
    let maxValue: Double
    let count: Int
}

struct TrendPoint: Identifiable, Equatable {
    let date: Date
    let value: Double
    var id: Date { date }
}

struct MetricStats: Identifiable {
    let type: String
    let displayName: String
    let unitLabel: String
    let mean: Double
    let median: Double
    let minValue: Double
    let maxValue: Double
    let p25: Double
    let p75: Double
    let dayCount: Int
    /// Fractional change of the most recent 7 days vs. the 7 days before, e.g. 0.12 = +12%.
    let weekOverWeekChange: Double?
    let latestValue: Double?
    let latestDate: Date?

    var id: String { type }
}

struct CorrelationFinding: Identifiable {
    let typeA: String
    let typeB: String
    let nameA: String
    let nameB: String
    let coefficient: Double
    let overlapDays: Int
    let strengthLabel: String

    var id: String { "\(typeA)|\(typeB)" }
    var isInverse: Bool { coefficient < 0 }
}

struct AnomalyFinding: Identifiable {
    let type: String
    let displayName: String
    let date: Date
    let value: Double
    let zScore: Double

    var id: String { "\(type)|\(date.timeIntervalSince1970)" }
    var isHigh: Bool { zScore > 0 }
}

// MARK: - Sleep Models

struct SleepNight {
    let nightOf: Date
    let asleepDuration: TimeInterval
    let inBedDuration: TimeInterval
    let stageDurations: [SleepStage: TimeInterval]
    let bedtime: Date
    let wakeTime: Date
}

enum SleepStage: String, CaseIterable {
    case core = "Core"
    case deep = "Deep"
    case rem = "REM"
    case unspecified = "Asleep"
    case awake = "Awake"
}

struct SleepSummary {
    let nightsAnalyzed: Int
    let avgAsleepDuration: TimeInterval
    let avgInBedDuration: TimeInterval
    /// asleep / inBed, 0...1
    let efficiency: Double
    /// Percentage of asleep time per stage, 0...100
    let stagePercents: [SleepStage: Double]
    /// 0-100, derived from bedtime variability (higher = more consistent).
    let consistencyScore: Double
    /// Standard deviation of bedtime, in minutes.
    let bedtimeStdMinutes: Double
    /// Cumulative shortfall vs. an 8h target over the most recent 30 nights.
    let sleepDebtLast30Days: TimeInterval
    let nightlyDurations: [TrendPoint]
}

// MARK: - Fun Facts

struct FunFact: Identifiable {
    let symbol: String
    let title: String
    let detail: String

    var id: String { title }
}

// MARK: - Digest

/// The single product of the analytics engine: consumed by the dashboard UI and the AI.
struct AnalyticsDigest {
    let generatedAt: Date
    let startDate: Date?
    let endDate: Date?
    let totalRecordCount: Int
    let stats: [MetricStats]
    let correlations: [CorrelationFinding]
    let anomalies: [AnomalyFinding]
    let sleep: SleepSummary?
    let funFacts: [FunFact]

    var isEmpty: Bool { stats.isEmpty && sleep == nil }

    /// Compact text rendering passed to the on-device language model.
    /// Raw records never leave the analytics layer.
    func renderedForAI() -> String {
        var lines: [String] = []
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd"

        if let start = startDate, let end = endDate {
            let days = Calendar.current.dateComponents([.day], from: start, to: end).day ?? 0
            lines.append("DATA RANGE: \(df.string(from: start)) to \(df.string(from: end)) (\(days) days, \(totalRecordCount) records)")
        }

        if !stats.isEmpty {
            lines.append("METRICS (per-day values):")
            for s in stats {
                var line = "- \(s.displayName): mean \(Self.fmt(s.mean)) \(s.unitLabel), median \(Self.fmt(s.median)), range \(Self.fmt(s.minValue))-\(Self.fmt(s.maxValue)), \(s.dayCount) days"
                if let wow = s.weekOverWeekChange {
                    line += String(format: ", week-over-week %+.0f%%", wow * 100)
                }
                lines.append(line)
            }
        }

        if !correlations.isEmpty {
            lines.append("CORRELATIONS (Pearson r across day-aligned values):")
            for c in correlations.prefix(8) {
                lines.append(String(format: "- %@ vs %@: r=%.2f (%@, %d overlapping days)", c.nameA, c.nameB, c.coefficient, c.strengthLabel, c.overlapDays))
            }
        }

        if !anomalies.isEmpty {
            lines.append("ANOMALOUS DAYS (|z|>2.5 vs 28-day rolling baseline):")
            for a in anomalies.prefix(10) {
                lines.append(String(format: "- %@ on %@: %@ (z=%+.1f, unusually %@)", a.displayName, df.string(from: a.date), Self.fmt(a.value), a.zScore, a.isHigh ? "high" : "low"))
            }
        }

        if let sleep {
            lines.append("SLEEP (\(sleep.nightsAnalyzed) nights):")
            lines.append(String(format: "- avg asleep %.1fh, avg in bed %.1fh, efficiency %.0f%%", sleep.avgAsleepDuration / 3600, sleep.avgInBedDuration / 3600, sleep.efficiency * 100))
            let stages = SleepStage.allCases.compactMap { stage -> String? in
                guard let pct = sleep.stagePercents[stage], pct > 0 else { return nil }
                return String(format: "%@ %.0f%%", stage.rawValue, pct)
            }
            if !stages.isEmpty {
                lines.append("- stage mix: " + stages.joined(separator: ", "))
            }
            lines.append(String(format: "- bedtime consistency score %.0f/100 (bedtime varies by ~%.0f min)", sleep.consistencyScore, sleep.bedtimeStdMinutes))
            lines.append(String(format: "- sleep debt vs 8h target, last 30 nights: %.1fh", sleep.sleepDebtLast30Days / 3600))
        }

        if !funFacts.isEmpty {
            lines.append("HIGHLIGHTS:")
            for f in funFacts {
                lines.append("- \(f.title): \(f.detail)")
            }
        }

        return lines.joined(separator: "\n")
    }

    private static func fmt(_ value: Double) -> String {
        if abs(value) >= 100 {
            return String(format: "%.0f", value)
        } else if abs(value) >= 1 {
            return String(format: "%.1f", value)
        }
        return String(format: "%.2f", value)
    }
}
