// Copyright 2025 Radim Simanek
// License: MIT

import SwiftUI
import Charts

struct AnalyticsView: View {
    @EnvironmentObject private var store: HealthDataStore

    @State private var selectedType: String?
    @State private var selectedRange: DateRange = .days90
    @State private var isRefreshingFromHealthKit = false
    @State private var refreshError: String?

    enum DateRange: String, CaseIterable, Identifiable {
        case days7 = "7D"
        case days30 = "30D"
        case days90 = "90D"
        case year1 = "1Y"
        case all = "All"

        var id: String { rawValue }

        var dayCount: Int? {
            switch self {
            case .days7: return 7
            case .days30: return 30
            case .days90: return 90
            case .year1: return 365
            case .all: return nil
            }
        }
    }

    private var availableTypes: [MetricStats] {
        store.digest?.stats ?? []
    }

    private var activeType: String? {
        selectedType ?? availableTypes.first?.type
    }

    var body: some View {
        NavigationStack {
            Group {
                if store.isComputing && !store.hasData {
                    ProgressView("Crunching your data...")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if !store.hasData {
                    emptyState
                } else {
                    dashboard
                }
            }
            .background(Theme.canvas)
            .navigationTitle("Analytics")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: refreshFromHealthKit) {
                        if isRefreshingFromHealthKit {
                            ProgressView()
                        } else {
                            Label("Refresh from HealthKit", systemImage: "arrow.clockwise.heart")
                        }
                    }
                    .disabled(isRefreshingFromHealthKit)
                }
            }
            .alert("HealthKit Refresh Failed", isPresented: Binding(
                get: { refreshError != nil },
                set: { if !$0 { refreshError = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(refreshError ?? "")
            }
        }
    }

    // MARK: - Empty state

    private var emptyState: some View {
        ScrollView {
            VStack(spacing: 16) {
                EmptyStateView(
                    symbol: "chart.xyaxis.line",
                    title: "No Data Yet",
                    message: "Analyze a Health export XML on the Import tab, or pull your existing data straight from HealthKit."
                )

                Button(action: refreshFromHealthKit) {
                    HStack {
                        Image(systemName: "arrow.clockwise.heart")
                        Text(isRefreshingFromHealthKit ? "Reading HealthKit..." : "Read from HealthKit")
                    }
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(isRefreshingFromHealthKit)
                .padding(.horizontal, 32)
            }
        }
    }

    // MARK: - Dashboard

    private var dashboard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                metricChips

                if let type = activeType {
                    trendCard(for: type)
                    statsCard(for: type)
                }

                if let digest = store.digest {
                    if !digest.correlations.isEmpty {
                        CorrelationsCard(correlations: digest.correlations)
                    }
                    if !digest.anomalies.isEmpty {
                        AnomaliesCard(anomalies: digest.anomalies)
                    }
                    if let sleep = digest.sleep {
                        SleepCard(sleep: sleep)
                    }
                    if !digest.funFacts.isEmpty {
                        FunFactsCard(facts: digest.funFacts)
                    }
                }
            }
            .padding()
        }
    }

    private var metricChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(availableTypes) { stats in
                    let isSelected = stats.type == activeType
                    Button(action: { selectedType = stats.type }) {
                        Text(stats.displayName)
                            .font(.system(.subheadline, design: .rounded).weight(isSelected ? .bold : .regular))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(isSelected ? Theme.teal : Theme.card)
                            .foregroundStyle(isSelected ? .white : Theme.ink)
                            .clipShape(Capsule())
                    }
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 2)
        }
    }

    // MARK: - Trend chart

    private func trendSeries(for type: String) -> [TrendPoint] {
        var series = AnalyticsEngine.dailySeries(for: type, in: store.dailyMetrics)
        if let days = selectedRange.dayCount, let lastDate = series.last?.date {
            let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: lastDate)!
            series = series.filter { $0.date >= cutoff }
        }
        // Smooth long ranges into weekly buckets so the chart stays readable.
        if series.count > 120 {
            series = AnalyticsEngine.rebucket(series, by: .weekOfYear)
        }
        return series
    }

    private func anomalies(for type: String, in series: [TrendPoint]) -> [AnomalyFinding] {
        guard let digest = store.digest, let first = series.first?.date, let last = series.last?.date else { return [] }
        return digest.anomalies.filter { $0.type == type && $0.date >= first && $0.date <= last }
    }

    private func trendCard(for type: String) -> some View {
        let series = trendSeries(for: type)
        let anomalyPoints = anomalies(for: type, in: series)
        let unitLabel = HealthKitHelper.unitLabel(for: type)

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                SectionHeader(
                    title: HealthKitHelper.supportedTypes[type]?.name ?? type,
                    symbol: "chart.xyaxis.line"
                )
                Picker("Range", selection: $selectedRange) {
                    ForEach(DateRange.allCases) { range in
                        Text(range.rawValue).tag(range)
                    }
                }
                .pickerStyle(.segmented)
                .frame(maxWidth: 220)
            }

            if series.isEmpty {
                Text("No data in this range.")
                    .font(.subheadline)
                    .foregroundStyle(Theme.subtleText)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
            } else {
                Chart {
                    ForEach(series) { point in
                        AreaMark(
                            x: .value("Date", point.date),
                            y: .value("Value", point.value)
                        )
                        .foregroundStyle(Theme.chartGradient)
                        .interpolationMethod(.catmullRom)

                        LineMark(
                            x: .value("Date", point.date),
                            y: .value("Value", point.value)
                        )
                        .foregroundStyle(Theme.teal)
                        .lineStyle(StrokeStyle(lineWidth: 2.5))
                        .interpolationMethod(.catmullRom)
                    }

                    ForEach(anomalyPoints) { anomaly in
                        PointMark(
                            x: .value("Date", anomaly.date),
                            y: .value("Value", anomaly.value)
                        )
                        .foregroundStyle(Theme.coral)
                        .symbolSize(90)
                    }
                }
                .chartYAxisLabel(unitLabel)
                .frame(height: 220)

                if !anomalyPoints.isEmpty {
                    Label("\(anomalyPoints.count) unusual day\(anomalyPoints.count == 1 ? "" : "s") highlighted", systemImage: "exclamationmark.circle.fill")
                        .font(.caption)
                        .foregroundStyle(Theme.coral)
                }
            }
        }
        .card()
    }

    // MARK: - Stats

    private func statsCard(for type: String) -> some View {
        Group {
            if let stats = availableTypes.first(where: { $0.type == type }) {
                VStack(alignment: .leading, spacing: 12) {
                    SectionHeader(title: "Statistics", symbol: "sum")

                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        StatTile(label: "Daily Mean", value: AnalyticsFormat.value(stats.mean), caption: stats.unitLabel)
                        StatTile(label: "Median", value: AnalyticsFormat.value(stats.median), caption: stats.unitLabel)
                        StatTile(label: "Days Tracked", value: "\(stats.dayCount)")
                        StatTile(label: "Min", value: AnalyticsFormat.value(stats.minValue))
                        StatTile(label: "Max", value: AnalyticsFormat.value(stats.maxValue))
                        if let wow = stats.weekOverWeekChange {
                            StatTile(
                                label: "Week / Week",
                                value: String(format: "%+.0f%%", wow * 100),
                                valueColor: wow >= 0 ? Theme.positive : Theme.coral
                            )
                        } else {
                            StatTile(label: "P25 – P75", value: "\(AnalyticsFormat.value(stats.p25))–\(AnalyticsFormat.value(stats.p75))")
                        }
                    }
                }
                .card()
            }
        }
    }

    // MARK: - Actions

    private func refreshFromHealthKit() {
        isRefreshingFromHealthKit = true
        Task {
            do {
                let result = try await HealthKitReader.shared.fetchDailyData()
                store.setHealthKitData(metrics: result.metrics, sleep: result.sleep)
            } catch {
                refreshError = error.localizedDescription
            }
            isRefreshingFromHealthKit = false
        }
    }
}

// MARK: - Shared formatting

enum AnalyticsFormat {
    static func value(_ value: Double) -> String {
        if abs(value) >= 10000 {
            return String(format: "%.1fk", value / 1000)
        } else if abs(value) >= 100 {
            return String(format: "%.0f", value)
        } else if abs(value) >= 1 {
            return String(format: "%.1f", value)
        }
        return String(format: "%.2f", value)
    }

    static func hours(_ interval: TimeInterval) -> String {
        let totalMinutes = Int(interval / 60)
        return "\(totalMinutes / 60)h \(totalMinutes % 60)m"
    }
}
