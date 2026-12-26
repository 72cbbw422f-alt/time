import SwiftUI
import UIKit

enum TimelineColor {
    // Locked TIMELINE Aurora identity: midnight glass, warm amber and luminous accents.
    static let accent = Color(red: 1.00, green: 0.66, blue: 0.20)
    static let navy = Color(red: 0.025, green: 0.045, blue: 0.085)
    static let surfaceDark = Color(red: 0.055, green: 0.075, blue: 0.125)
    static let canvas = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.025, green: 0.045, blue: 0.085, alpha: 1)
            : UIColor(red: 0.965, green: 0.955, blue: 0.935, alpha: 1)
    })
    static let card = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.075, green: 0.095, blue: 0.15, alpha: 0.78)
            : UIColor(red: 0.99, green: 0.98, blue: 0.96, alpha: 0.88)
    })
    static let textSecondary = Color.secondary
    static let sky = Color(red: 0.20, green: 0.82, blue: 0.96)
    static let mint = Color(red: 0.34, green: 0.92, blue: 0.69)
    static let violet = Color(red: 0.76, green: 0.43, blue: 1.00)
    static let amber = Color(red: 1.00, green: 0.68, blue: 0.22)
    static let rose = Color(red: 1.00, green: 0.36, blue: 0.56)

    static let auroraGradient = LinearGradient(
        colors: [violet, sky, mint, amber],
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
    @Environment(\.colorScheme) private var colorScheme

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                LinearGradient(
                    colors: isDark
                        ? [
                            TimelineColor.navy,
                            Color(red: 0.045, green: 0.065, blue: 0.12),
                            Color(red: 0.10, green: 0.055, blue: 0.12)
                        ]
                        : [
                            Color(red: 0.965, green: 0.955, blue: 0.935),
                            Color(red: 0.94, green: 0.95, blue: 0.965),
                            Color(red: 0.97, green: 0.935, blue: 0.91)
                        ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                // Cinematic Aurora atmosphere: concentrated light sources, a deep
                // midnight base and a restrained horizon glow behind the glass UI.
                RadialGradient(
                    colors: [TimelineColor.amber.opacity(isDark ? 0.24 : 0.15), .clear],
                    center: .topTrailing,
                    startRadius: 8,
                    endRadius: geometry.size.width * 0.92
                )
                RadialGradient(
                    colors: [TimelineColor.violet.opacity(isDark ? 0.20 : 0.10), .clear],
                    center: .center,
                    startRadius: 12,
                    endRadius: geometry.size.width * 0.88
                )
                RadialGradient(
                    colors: [TimelineColor.sky.opacity(isDark ? 0.13 : 0.08), .clear],
                    center: .bottomLeading,
                    startRadius: 4,
                    endRadius: geometry.size.width * 0.82
                )
                Circle()
                    .fill(TimelineColor.amber.opacity(isDark ? 0.14 : 0.07))
                    .frame(width: geometry.size.width * 0.66)
                    .blur(radius: isDark ? 105 : 120)
                    .offset(x: geometry.size.width * 0.40, y: -geometry.size.height * 0.28)
                Circle()
                    .fill(TimelineColor.violet.opacity(isDark ? 0.12 : 0.06))
                    .frame(width: geometry.size.width * 0.84)
                    .blur(radius: isDark ? 115 : 130)
                    .offset(x: -geometry.size.width * 0.40, y: geometry.size.height * 0.22)
                LinearGradient(
                    colors: [.clear, TimelineColor.navy.opacity(isDark ? 0.30 : 0.015), .clear],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .clipped()
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

/// Translucent glass surface used throughout the Aurora interface.
struct TimelineSectionCard<Content: View>: View {
    var tint: Color = TimelineColor.accent
    var padding: CGFloat = 14
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: TimelineMetrics.cardRadius, style: .continuous))
            .background(TimelineColor.card.opacity(0.84), in: RoundedRectangle(cornerRadius: TimelineMetrics.cardRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: TimelineMetrics.cardRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [tint.opacity(0.42), Color.white.opacity(0.10), tint.opacity(0.12)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
            }
            .shadow(color: tint.opacity(0.07), radius: 16, x: 0, y: 7)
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
                    .font(.system(.largeTitle, design: .serif, weight: .bold))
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
            .font(.system(.headline, design: .serif, weight: .semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(TimelineColor.auroraGradient, in: Capsule())
            .shadow(color: TimelineColor.violet.opacity(configuration.isPressed ? 0.12 : 0.28), radius: configuration.isPressed ? 5 : 13, x: 0, y: 6)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.18), value: configuration.isPressed)
    }
}
