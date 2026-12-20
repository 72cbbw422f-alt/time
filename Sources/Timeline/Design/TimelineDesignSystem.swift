import SwiftUI
import UIKit

enum TimelineColor {
    // Editorial: warm paper, ink, terracotta and restrained calendar accents.
    static let accent = Color(red: 0.62, green: 0.24, blue: 0.13)
    static let navy = Color(red: 0.12, green: 0.10, blue: 0.09)
    static let surfaceDark = Color(red: 0.15, green: 0.13, blue: 0.12)
    static let canvas = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.105, green: 0.095, blue: 0.085, alpha: 1)
            : UIColor(red: 0.976, green: 0.953, blue: 0.922, alpha: 1)
    })
    static let card = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.16, green: 0.145, blue: 0.13, alpha: 1)
            : UIColor(red: 0.950, green: 0.925, blue: 0.885, alpha: 1)
    })
    static let textSecondary = Color.secondary
    static let sky = Color(red: 0.12, green: 0.55, blue: 0.53)
    static let mint = Color(red: 0.35, green: 0.55, blue: 0.39)
    static let violet = Color(red: 0.57, green: 0.39, blue: 0.47)
    static let amber = Color(red: 0.72, green: 0.52, blue: 0.20)
    static let rose = Color(red: 0.68, green: 0.37, blue: 0.31)

    static let auroraGradient = LinearGradient(
        colors: [accent, amber, mint],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static func event(_ category: AgendaCategory) -> Color {
        switch category {
        case .work: sky
        case .focus: violet
        case .family: rose
        case .personal: amber
        case .health: mint
        }
    }

    static func event(_ item: AgendaItem) -> Color {
        guard let hex = item.calendarColorHex,
              let value = UInt64(hex, radix: 16) else {
            return event(item.category)
        }
        return Color(
            red: Double((value >> 16) & 0xFF) / 255,
            green: Double((value >> 8) & 0xFF) / 255,
            blue: Double(value & 0xFF) / 255
        )
    }
}

enum TimelineMetrics {
    static let pageHorizontal: CGFloat = 18
    static let cardRadius: CGFloat = 24
    static let cardSpacing: CGFloat = 14
    static let dateTileRadius: CGFloat = 17
}

/// Warm editorial canvas shared by the app's primary destinations.
struct TimelineAuroraBackground: View {
    var body: some View {
        TimelineColor.canvas
            .ignoresSafeArea()
            .accessibilityHidden(true)
    }
}

/// Quiet paper-like surface with a fine border instead of glass effects.
struct TimelineSectionCard<Content: View>: View {
    var tint: Color = TimelineColor.accent
    var padding: CGFloat = 14
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background(TimelineColor.card, in: RoundedRectangle(cornerRadius: TimelineMetrics.cardRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: TimelineMetrics.cardRadius, style: .continuous)
                    .strokeBorder(tint.opacity(0.13), lineWidth: 0.8)
            }
    }
}

struct TimelineScreenTitle: View {
    let title: String
    var subtitle: String? = nil
    var symbol: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 10) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(TimelineColor.auroraGradient)
                }
                Text(title)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .tracking(-0.9)
                    .foregroundStyle(.primary)
            }
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Shared gradient capsule used for primary Aurora actions.
struct TimelineAuroraActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.headline, design: .rounded, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(TimelineColor.auroraGradient, in: Capsule())
            .shadow(color: TimelineColor.violet.opacity(configuration.isPressed ? 0.12 : 0.28), radius: configuration.isPressed ? 5 : 13, x: 0, y: 6)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}
