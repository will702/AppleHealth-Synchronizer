// Copyright 2025 Radim Simanek
// License: MIT

import SwiftUI

// MARK: - Palette

extension Color {
    /// Adaptive color helper: one value for light mode, one for dark.
    init(light: UIColor, dark: UIColor) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }
}

/// "Clinical-warm" identity: deep ink and teal with a coral accent,
/// warm paper backgrounds in light mode, deep blue-black in dark mode.
enum Theme {
    static let canvas = Color(
        light: UIColor(red: 0.980, green: 0.969, blue: 0.949, alpha: 1),   // warm paper
        dark: UIColor(red: 0.047, green: 0.078, blue: 0.094, alpha: 1)     // deep ink
    )

    static let card = Color(
        light: .white,
        dark: UIColor(red: 0.086, green: 0.137, blue: 0.169, alpha: 1)
    )

    static let ink = Color(
        light: UIColor(red: 0.086, green: 0.149, blue: 0.180, alpha: 1),
        dark: UIColor(red: 0.925, green: 0.949, blue: 0.941, alpha: 1)
    )

    static let teal = Color(
        light: UIColor(red: 0.090, green: 0.494, blue: 0.537, alpha: 1),
        dark: UIColor(red: 0.247, green: 0.655, blue: 0.710, alpha: 1)
    )

    static let coral = Color(
        light: UIColor(red: 1.000, green: 0.420, blue: 0.341, alpha: 1),
        dark: UIColor(red: 1.000, green: 0.478, blue: 0.404, alpha: 1)
    )

    static let positive = Color(
        light: UIColor(red: 0.180, green: 0.545, blue: 0.341, alpha: 1),
        dark: UIColor(red: 0.353, green: 0.718, blue: 0.506, alpha: 1)
    )

    static let subtleText = Color(
        light: UIColor(red: 0.396, green: 0.467, blue: 0.490, alpha: 1),
        dark: UIColor(red: 0.557, green: 0.635, blue: 0.655, alpha: 1)
    )

    static let chartGradient = LinearGradient(
        colors: [teal.opacity(0.45), teal.opacity(0.02)],
        startPoint: .top,
        endPoint: .bottom
    )
}

// MARK: - Shared components

struct CardBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(Theme.card)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .shadow(color: Color.black.opacity(0.06), radius: 8, y: 3)
    }
}

extension View {
    func card() -> some View {
        modifier(CardBackground())
    }
}

struct SectionHeader: View {
    let title: String
    var symbol: String? = nil

    var body: some View {
        HStack(spacing: 6) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.teal)
            }
            Text(title)
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(Theme.ink)
            Spacer()
        }
    }
}

struct StatTile: View {
    let label: String
    let value: String
    var caption: String? = nil
    var valueColor: Color = Theme.ink

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .font(.caption)
                .foregroundStyle(Theme.subtleText)
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.bold))
                .foregroundStyle(valueColor)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if let caption {
                Text(caption)
                    .font(.caption2)
                    .foregroundStyle(Theme.subtleText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Theme.canvas)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct EmptyStateView: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 44))
                .foregroundStyle(Theme.teal.opacity(0.5))
            Text(title)
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(Theme.ink)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(Theme.subtleText)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 60)
        .padding(.horizontal, 32)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = Theme.teal

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded).weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(color.opacity(configuration.isPressed ? 0.75 : 1))
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}
