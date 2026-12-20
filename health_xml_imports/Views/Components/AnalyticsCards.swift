// Copyright 2025 Radim Simanek
// License: MIT

import SwiftUI
import Charts

// MARK: - Correlations

struct CorrelationsCard: View {
    let correlations: [CorrelationFinding]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Correlations", symbol: "arrow.triangle.swap")

            ForEach(correlations.prefix(6)) { finding in
                HStack(spacing: 12) {
                    Text(String(format: "%+.2f", finding.coefficient))
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(finding.isInverse ? Theme.coral : Theme.teal)
                        .frame(width: 54, alignment: .leading)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(finding.nameA) × \(finding.nameB)")
                            .font(.subheadline)
                            .foregroundStyle(Theme.ink)
                        Text("\(finding.strengthLabel.capitalized) · \(finding.overlapDays) shared days")
                            .font(.caption)
                            .foregroundStyle(Theme.subtleText)
                    }
                    Spacer()
                }
                .padding(.vertical, 4)
            }

            Text("Correlation is not causation — these are statistical relationships in your data.")
                .font(.caption2)
                .foregroundStyle(Theme.subtleText)
        }
        .card()
    }
}

// MARK: - Anomalies

struct AnomaliesCard: View {
    let anomalies: [AnomalyFinding]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Unusual Days", symbol: "exclamationmark.triangle")

            ForEach(anomalies.prefix(6)) { anomaly in
                HStack(spacing: 12) {
                    Image(systemName: anomaly.isHigh ? "arrow.up.circle.fill" : "arrow.down.circle.fill")
                        .foregroundStyle(anomaly.isHigh ? Theme.coral : Theme.teal)

                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(anomaly.displayName): \(AnalyticsFormat.value(anomaly.value))")
                            .font(.subheadline)
                            .foregroundStyle(Theme.ink)
                        Text("\(anomaly.date.formatted(date: .abbreviated, time: .omitted)) · \(String(format: "%.1f", abs(anomaly.zScore)))σ from your norm")
                            .font(.caption)
                            .foregroundStyle(Theme.subtleText)
                    }
                    Spacer()
                }
                .padding(.vertical, 4)
            }
        }
        .card()
    }
}

// MARK: - Sleep

struct SleepCard: View {
    let sleep: SleepSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Sleep", symbol: "moon.zzz.fill")

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                StatTile(label: "Avg Asleep", value: AnalyticsFormat.hours(sleep.avgAsleepDuration), caption: "per night")
                StatTile(label: "Efficiency", value: String(format: "%.0f%%", sleep.efficiency * 100), caption: "asleep / in bed")
                StatTile(
                    label: "Consistency",
                    value: String(format: "%.0f", sleep.consistencyScore),
                    caption: "out of 100",
                    valueColor: sleep.consistencyScore >= 70 ? Theme.positive : Theme.coral
                )
            }

            if sleep.stagePercents.values.contains(where: { $0 > 0 }) {
                SleepStageBar(percents: sleep.stagePercents)
            }

            if sleep.sleepDebtLast30Days > 0 {
                Label(
                    String(format: "%.1f hours of sleep debt over the last 30 nights (vs an 8h target)", sleep.sleepDebtLast30Days / 3600),
                    systemImage: "clock.badge.exclamationmark"
                )
                .font(.caption)
                .foregroundStyle(Theme.subtleText)
            }

            if sleep.nightlyDurations.count >= 7 {
                Chart(sleep.nightlyDurations.suffix(60)) { point in
                    BarMark(
                        x: .value("Night", point.date),
                        y: .value("Hours", point.value)
                    )
                    .foregroundStyle(point.value >= 7 ? Theme.teal : Theme.coral.opacity(0.8))
                }
                .chartYAxisLabel("h")
                .frame(height: 140)
            }
        }
        .card()
    }
}

struct SleepStageBar: View {
    let percents: [SleepStage: Double]

    private static let stageColors: [SleepStage: Color] = [
        .deep: Theme.teal,
        .core: Theme.teal.opacity(0.6),
        .rem: Theme.coral.opacity(0.85),
        .unspecified: Theme.subtleText.opacity(0.5)
    ]

    private var visibleStages: [SleepStage] {
        [.deep, .core, .rem, .unspecified].filter { (percents[$0] ?? 0) > 0.5 }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geometry in
                HStack(spacing: 2) {
                    ForEach(visibleStages, id: \.self) { stage in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Self.stageColors[stage] ?? Theme.subtleText)
                            .frame(width: max(4, geometry.size.width * (percents[stage] ?? 0) / 100))
                    }
                }
            }
            .frame(height: 14)

            HStack(spacing: 12) {
                ForEach(visibleStages, id: \.self) { stage in
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Self.stageColors[stage] ?? Theme.subtleText)
                            .frame(width: 7, height: 7)
                        Text("\(stage.rawValue) \(String(format: "%.0f%%", percents[stage] ?? 0))")
                            .font(.caption2)
                            .foregroundStyle(Theme.subtleText)
                    }
                }
            }
        }
    }
}

// MARK: - Fun facts

struct FunFactsCard: View {
    let facts: [FunFact]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Highlights", symbol: "star.fill")

            ForEach(facts) { fact in
                HStack(spacing: 12) {
                    Image(systemName: fact.symbol)
                        .font(.title3)
                        .foregroundStyle(Theme.coral)
                        .frame(width: 32)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(fact.title)
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(Theme.ink)
                        Text(fact.detail)
                            .font(.caption)
                            .foregroundStyle(Theme.subtleText)
                    }
                    Spacer()
                }
                .padding(.vertical, 4)
            }
        }
        .card()
    }
}
