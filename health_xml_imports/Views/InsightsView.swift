// Copyright 2025 Radim Simanek
// License: MIT

import SwiftUI

struct InsightsView: View {
    @EnvironmentObject private var store: HealthDataStore
    @StateObject private var generator = HealthInsightsGenerator()

    private var availability: HealthInsightsGenerator.Availability {
        HealthInsightsGenerator.checkAvailability()
    }

    var body: some View {
        NavigationStack {
            Group {
                if let digest = store.digest {
                    content(for: digest)
                } else {
                    EmptyStateView(
                        symbol: "sparkles",
                        title: "Nothing to Analyze Yet",
                        message: "Analyze a Health export on the Import tab, or read from HealthKit on the Analytics tab, and your AI summary will be generated here."
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(Theme.canvas)
            .navigationTitle("Insights")
        }
    }

    private func content(for digest: AnalyticsDigest) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                overviewCard(digest)

                switch availability {
                case .available:
                    aiCard(digest)
                case .unavailable(let reason):
                    unavailableCard(reason: reason, digest: digest)
                }

                disclaimer
            }
            .padding()
        }
    }

    // MARK: - Overview

    private func overviewCard(_ digest: AnalyticsDigest) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Your Data at a Glance", symbol: "doc.text.magnifyingglass")

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                StatTile(label: "Records", value: digest.totalRecordCount.formatted())
                StatTile(label: "Metrics", value: "\(digest.stats.count)")
                if let start = digest.startDate, let end = digest.endDate {
                    let days = Calendar.current.dateComponents([.day], from: start, to: end).day ?? 0
                    StatTile(label: "Days Covered", value: "\(days)")
                }
            }
        }
        .card()
    }

    // MARK: - AI summary

    private func aiCard(_ digest: AnalyticsDigest) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "AI Health Summary", symbol: "sparkles")

            Text("Generated entirely on this device with Apple Intelligence. Your health data never leaves your phone.")
                .font(.caption)
                .foregroundStyle(Theme.subtleText)

            switch generator.state {
            case .idle:
                Button(action: { generator.generate(from: digest) }) {
                    Label("Generate Summary", systemImage: "sparkles")
                }
                .buttonStyle(PrimaryButtonStyle(color: Theme.coral))

            case .generating:
                if generator.output.isEmpty {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Thinking about your data...")
                            .font(.subheadline)
                            .foregroundStyle(Theme.subtleText)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                } else {
                    streamingText
                }

            case .finished:
                streamingText

                Button(action: { generator.generate(from: digest) }) {
                    Label("Regenerate", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)

            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline)
                    .foregroundStyle(Theme.coral)

                Button(action: { generator.generate(from: digest) }) {
                    Label("Try Again", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
            }
        }
        .card()
    }

    private var streamingText: some View {
        Text(LocalizedStringKey(generator.output))
            .font(.system(.body, design: .rounded))
            .foregroundStyle(Theme.ink)
            .frame(maxWidth: .infinity, alignment: .leading)
            .animation(.easeOut(duration: 0.15), value: generator.output)
    }

    // MARK: - Fallback when AI is unavailable

    private func unavailableCard(reason: String, digest: AnalyticsDigest) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "AI Health Summary", symbol: "sparkles")

            Label(reason, systemImage: "info.circle.fill")
                .font(.subheadline)
                .foregroundStyle(Theme.subtleText)

            Divider()

            Text("Here is your computed digest instead:")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.ink)

            Text(digest.renderedForAI())
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(Theme.subtleText)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(Theme.canvas)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .card()
    }

    private var disclaimer: some View {
        Label(
            "Not medical advice. These insights are statistical observations about your own data. Talk to a healthcare professional about anything that concerns you.",
            systemImage: "cross.case"
        )
        .font(.caption2)
        .foregroundStyle(Theme.subtleText)
        .padding(.horizontal, 4)
    }
}
