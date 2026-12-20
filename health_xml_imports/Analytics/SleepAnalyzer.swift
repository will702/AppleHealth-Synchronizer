// Copyright 2025 Radim Simanek
// License: MIT

import Foundation
import HealthKit

enum SleepAnalyzer {

    static let sleepTargetHours = 8.0

    /// Groups raw sleep samples into nights. A sample belongs to the night of
    /// the day it started on, where days roll over at noon (so a 1 AM bedtime
    /// still counts toward the previous evening's night).
    static func nights(from records: [SleepRecord], calendar: Calendar = .current) -> [SleepNight] {
        guard !records.isEmpty else { return [] }

        var grouped: [Date: [SleepRecord]] = [:]
        for record in records {
            let shifted = record.startDate.addingTimeInterval(-12 * 3600)
            let night = calendar.startOfDay(for: shifted)
            grouped[night, default: []].append(record)
        }

        return grouped.map { night, nightRecords in
            var stageDurations: [SleepStage: TimeInterval] = [:]
            var inBedDuration: TimeInterval = 0

            for record in nightRecords {
                let duration = record.endDate.timeIntervalSince(record.startDate)
                switch record.value {
                case .inBed:
                    inBedDuration += duration
                case .asleepCore:
                    stageDurations[.core, default: 0] += duration
                case .asleepDeep:
                    stageDurations[.deep, default: 0] += duration
                case .asleepREM:
                    stageDurations[.rem, default: 0] += duration
                case .awake:
                    stageDurations[.awake, default: 0] += duration
                default:
                    stageDurations[.unspecified, default: 0] += duration
                }
            }

            let asleep = stageDurations
                .filter { $0.key != .awake }
                .values.reduce(0, +)

            // Sources that don't log explicit in-bed samples: approximate with
            // the asleep + awake span.
            if inBedDuration == 0 {
                inBedDuration = asleep + (stageDurations[.awake] ?? 0)
            }

            let bedtime = nightRecords.map(\.startDate).min() ?? night
            let wakeTime = nightRecords.map(\.endDate).max() ?? night

            return SleepNight(
                nightOf: night,
                asleepDuration: asleep,
                inBedDuration: inBedDuration,
                stageDurations: stageDurations,
                bedtime: bedtime,
                wakeTime: wakeTime
            )
        }
        .sorted { $0.nightOf < $1.nightOf }
    }

    static func summarize(_ records: [SleepRecord], calendar: Calendar = .current) -> SleepSummary? {
        let allNights = nights(from: records, calendar: calendar)
            .filter { $0.asleepDuration > 0 }
        guard !allNights.isEmpty else { return nil }

        let asleepDurations = allNights.map(\.asleepDuration)
        let inBedDurations = allNights.map(\.inBedDuration)
        let avgAsleep = AnalyticsEngine.mean(asleepDurations)
        let avgInBed = AnalyticsEngine.mean(inBedDurations)
        let efficiency = avgInBed > 0 ? min(avgAsleep / avgInBed, 1.0) : 1.0

        // Stage mix as percent of total asleep time.
        var stageTotals: [SleepStage: TimeInterval] = [:]
        for night in allNights {
            for (stage, duration) in night.stageDurations where stage != .awake {
                stageTotals[stage, default: 0] += duration
            }
        }
        let totalAsleep = stageTotals.values.reduce(0, +)
        var stagePercents: [SleepStage: Double] = [:]
        if totalAsleep > 0 {
            for (stage, duration) in stageTotals {
                stagePercents[stage] = duration / totalAsleep * 100
            }
        }

        // Bedtime consistency: minutes after noon of the night day, so times
        // around midnight don't wrap. Score is 100 at zero variance, dropping
        // one point per minute of standard deviation.
        let bedtimeMinutes = allNights.map { night -> Double in
            night.bedtime.timeIntervalSince(night.nightOf.addingTimeInterval(12 * 3600)) / 60
        }
        let bedtimeStd = AnalyticsEngine.standardDeviation(bedtimeMinutes)
        let consistencyScore = max(0, min(100, 100 - bedtimeStd))

        let target = sleepTargetHours * 3600
        let debt = allNights.suffix(30).reduce(0.0) { partial, night in
            partial + max(0, target - night.asleepDuration)
        }

        let nightlyTrend = allNights.map {
            TrendPoint(date: $0.nightOf, value: $0.asleepDuration / 3600)
        }

        return SleepSummary(
            nightsAnalyzed: allNights.count,
            avgAsleepDuration: avgAsleep,
            avgInBedDuration: avgInBed,
            efficiency: efficiency,
            stagePercents: stagePercents,
            consistencyScore: consistencyScore,
            bedtimeStdMinutes: bedtimeStd,
            sleepDebtLast30Days: debt,
            nightlyDurations: nightlyTrend
        )
    }
}
