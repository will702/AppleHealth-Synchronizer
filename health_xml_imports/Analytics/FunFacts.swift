// Copyright 2025 Radim Simanek
// License: MIT

import Foundation
import HealthKit

enum FunFacts {

    static func compute(metrics: [DailyMetric], workouts: [WorkoutRecord], calendar: Calendar = .current) -> [FunFact] {
        var facts: [FunFact] = []

        let steps = AnalyticsEngine.dailySeries(for: "HKQuantityTypeIdentifierStepCount", in: metrics)

        // Best step day
        if let best = steps.max(by: { $0.value < $1.value }) {
            let df = DateFormatter()
            df.dateStyle = .medium
            facts.append(FunFact(
                symbol: "trophy.fill",
                title: "Personal best",
                detail: "\(Int(best.value).formatted()) steps on \(df.string(from: best.date))"
            ))
        }

        // Longest streak of 5000+ step days
        if !steps.isEmpty {
            let streak = longestStreak(in: steps, calendar: calendar) { $0 >= 5000 }
            if streak >= 3 {
                facts.append(FunFact(
                    symbol: "flame.fill",
                    title: "Longest streak",
                    detail: "\(streak) consecutive days with 5,000+ steps"
                ))
            }
        }

        // Most active weekday (by average steps)
        if steps.count >= 14 {
            var byWeekday: [Int: [Double]] = [:]
            for point in steps {
                byWeekday[calendar.component(.weekday, from: point.date), default: []].append(point.value)
            }
            if let (weekday, values) = byWeekday.max(by: { AnalyticsEngine.mean($0.value) < AnalyticsEngine.mean($1.value) }) {
                let name = calendar.weekdaySymbols[weekday - 1]
                facts.append(FunFact(
                    symbol: "calendar",
                    title: "Most active day",
                    detail: "\(name)s average \(Int(AnalyticsEngine.mean(values)).formatted()) steps"
                ))
            }

            // Weekend vs weekday contrast
            let weekendValues = steps.filter { calendar.isDateInWeekend($0.date) }.map(\.value)
            let weekdayValues = steps.filter { !calendar.isDateInWeekend($0.date) }.map(\.value)
            if !weekendValues.isEmpty, !weekdayValues.isEmpty {
                let weekendMean = AnalyticsEngine.mean(weekendValues)
                let weekdayMean = AnalyticsEngine.mean(weekdayValues)
                if weekdayMean > 0 {
                    let delta = (weekendMean - weekdayMean) / weekdayMean * 100
                    if abs(delta) >= 10 {
                        facts.append(FunFact(
                            symbol: "sun.max.fill",
                            title: delta > 0 ? "Weekend warrior" : "Weekday mover",
                            detail: String(format: "You move %.0f%% %@ on weekends", abs(delta), delta > 0 ? "more" : "less")
                        ))
                    }
                }
            }
        }

        // Total distance in marathons
        let distance = AnalyticsEngine.dailySeries(for: "HKQuantityTypeIdentifierDistanceWalkingRunning", in: metrics)
        let totalMeters = distance.map(\.value).reduce(0, +)
        if totalMeters > 42_195 {
            let marathons = totalMeters / 42_195
            facts.append(FunFact(
                symbol: "figure.run",
                title: "Distance covered",
                detail: String(format: "%.0f km walked or run — that's %.1f marathons", totalMeters / 1000, marathons)
            ))
        }

        // Flights climbed as building equivalents (Empire State Building: 102 floors)
        let flights = AnalyticsEngine.dailySeries(for: "HKQuantityTypeIdentifierFlightsClimbed", in: metrics)
        let totalFlights = flights.map(\.value).reduce(0, +)
        if totalFlights >= 102 {
            facts.append(FunFact(
                symbol: "building.2.fill",
                title: "Vertical gains",
                detail: String(format: "%.0f flights climbed — the Empire State Building %.1f times", totalFlights, totalFlights / 102)
            ))
        }

        // Workout favorites
        if !workouts.isEmpty {
            var counts: [HKWorkoutActivityType: Int] = [:]
            for workout in workouts {
                counts[workout.activityType, default: 0] += 1
            }
            if let (favorite, count) = counts.max(by: { $0.value < $1.value }), count >= 3 {
                let totalHours = workouts.map(\.duration).reduce(0, +) / 3600
                facts.append(FunFact(
                    symbol: "heart.circle.fill",
                    title: "Favorite workout",
                    detail: String(format: "%@ × %d (%.0f hours of workouts overall)", displayName(for: favorite), count, totalHours)
                ))
            }
        }

        return facts
    }

    /// Longest run of consecutive calendar days whose value passes `predicate`.
    static func longestStreak(in series: [TrendPoint], calendar: Calendar = .current, predicate: (Double) -> Bool) -> Int {
        var longest = 0
        var current = 0
        var previousDate: Date?

        for point in series.sorted(by: { $0.date < $1.date }) {
            guard predicate(point.value) else {
                current = 0
                previousDate = nil
                continue
            }
            if let previous = previousDate,
               let dayGap = calendar.dateComponents([.day], from: previous, to: point.date).day,
               dayGap == 1 {
                current += 1
            } else {
                current = 1
            }
            previousDate = point.date
            longest = max(longest, current)
        }
        return longest
    }

    private static func displayName(for type: HKWorkoutActivityType) -> String {
        switch type {
        case .running: return "Running"
        case .walking: return "Walking"
        case .cycling: return "Cycling"
        case .swimming: return "Swimming"
        case .yoga: return "Yoga"
        case .functionalStrengthTraining: return "Strength Training"
        case .hiking: return "Hiking"
        case .elliptical: return "Elliptical"
        case .rowing: return "Rowing"
        case .stairClimbing: return "Stair Climbing"
        case .highIntensityIntervalTraining: return "HIIT"
        case .pilates: return "Pilates"
        case .dance: return "Dance"
        case .coreTraining: return "Core Training"
        case .crossTraining: return "Cross Training"
        default: return "Workout"
        }
    }
}
