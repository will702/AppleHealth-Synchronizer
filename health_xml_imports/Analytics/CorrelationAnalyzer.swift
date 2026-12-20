// Copyright 2025 Radim Simanek
// License: MIT

import Foundation

enum CorrelationAnalyzer {

    static let minimumOverlapDays = 14

    /// Pearson correlation coefficient for two equal-length series.
    static func pearson(_ xs: [Double], _ ys: [Double]) -> Double? {
        guard xs.count == ys.count, xs.count >= 2 else { return nil }
        let n = Double(xs.count)
        let meanX = xs.reduce(0, +) / n
        let meanY = ys.reduce(0, +) / n

        var covariance = 0.0
        var varianceX = 0.0
        var varianceY = 0.0
        for i in 0..<xs.count {
            let dx = xs[i] - meanX
            let dy = ys[i] - meanY
            covariance += dx * dy
            varianceX += dx * dx
            varianceY += dy * dy
        }
        guard varianceX > 0, varianceY > 0 else { return nil }
        return covariance / (varianceX.squareRoot() * varianceY.squareRoot())
    }

    static func strengthLabel(for r: Double) -> String {
        let magnitude = abs(r)
        let strength: String
        switch magnitude {
        case 0.7...: strength = "strong"
        case 0.5..<0.7: strength = "moderate"
        case 0.3..<0.5: strength = "weak"
        default: strength = "negligible"
        }
        return r < 0 ? "\(strength) inverse relationship" : "\(strength) relationship"
    }

    /// All pairwise correlations with at least `minimumOverlapDays` shared days
    /// and |r| >= 0.3, ranked by |r|.
    static func findings(in metrics: [DailyMetric], maxResults: Int = 12) -> [CorrelationFinding] {
        var seriesByType: [String: [Date: Double]] = [:]
        for metric in metrics {
            seriesByType[metric.type, default: [:]][metric.day] = AnalyticsEngine.dailyValue(of: metric)
        }

        // Only correlate types with enough data to ever pass the overlap bar.
        let types = seriesByType.keys
            .filter { seriesByType[$0]!.count >= minimumOverlapDays }
            .sorted()

        var results: [CorrelationFinding] = []

        for i in 0..<types.count {
            for j in (i + 1)..<types.count {
                let typeA = types[i]
                let typeB = types[j]
                let seriesA = seriesByType[typeA]!
                let seriesB = seriesByType[typeB]!

                let sharedDays = Set(seriesA.keys).intersection(seriesB.keys).sorted()
                guard sharedDays.count >= minimumOverlapDays else { continue }

                let xs = sharedDays.map { seriesA[$0]! }
                let ys = sharedDays.map { seriesB[$0]! }
                guard let r = pearson(xs, ys), abs(r) >= 0.3 else { continue }

                results.append(CorrelationFinding(
                    typeA: typeA,
                    typeB: typeB,
                    nameA: HealthKitHelper.supportedTypes[typeA]?.name ?? typeA,
                    nameB: HealthKitHelper.supportedTypes[typeB]?.name ?? typeB,
                    coefficient: r,
                    overlapDays: sharedDays.count,
                    strengthLabel: strengthLabel(for: r)
                ))
            }
        }

        return results
            .sorted { abs($0.coefficient) > abs($1.coefficient) }
            .prefix(maxResults)
            .map { $0 }
    }
}
