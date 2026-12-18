import SwiftUI

enum TimelineColor {
    // Aurora identity: cool light, deep night surfaces and restrained spectral accents.
    static let accent = Color(red: 0.30, green: 0.48, blue: 1.00)
    static let navy = Color(red: 0.025, green: 0.035, blue: 0.095)
    static let surfaceDark = Color(red: 0.055, green: 0.075, blue: 0.16)
    static let canvas = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let textSecondary = Color.secondary
    static let sky = Color(red: 0.20, green: 0.72, blue: 0.96)
    static let mint = Color(red: 0.20, green: 0.82, blue: 0.72)
    static let violet = Color(red: 0.60, green: 0.43, blue: 0.98)
    static let amber = Color(red: 1.00, green: 0.68, blue: 0.35)
    static let rose = Color(red: 0.98, green: 0.43, blue: 0.68)

    static let auroraGradient = LinearGradient(
        colors: [violet, sky, mint],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static func event(_ category: AgendaCategory) -> Color {
        switch category {
        case .work: Color(red: 0.25, green: 0.57, blue: 0.98)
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
    static let cardRadius: CGFloat = 20
    static let cardSpacing: CGFloat = 12
    static let dateTileRadius: CGFloat = 15
}

/// A low-contrast aurora wash that adapts to both system appearances.
struct TimelineAuroraBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                TimelineColor.canvas
                Ellipse()
                    .fill(TimelineColor.violet.opacity(colorScheme == .dark ? 0.17 : 0.10))
                    .frame(width: proxy.size.width * 0.95, height: proxy.size.height * 0.34)
                    .blur(radius: 70)
                    .offset(x: proxy.size.width * 0.28, y: -proxy.size.height * 0.36)
                Ellipse()
                    .fill(TimelineColor.sky.opacity(colorScheme == .dark ? 0.13 : 0.08))
                    .frame(width: proxy.size.width * 0.90, height: proxy.size.height * 0.30)
                    .blur(radius: 76)
                    .offset(x: -proxy.size.width * 0.30, y: -proxy.size.height * 0.05)
                Ellipse()
                    .fill(TimelineColor.mint.opacity(colorScheme == .dark ? 0.09 : 0.06))
                    .frame(width: proxy.size.width * 0.85, height: proxy.size.height * 0.25)
                    .blur(radius: 82)
                    .offset(x: proxy.size.width * 0.24, y: proxy.size.height * 0.30)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .ignoresSafeArea()
        }
        .accessibilityHidden(true)
    }
}

/// A translucent, softly illuminated container shared by primary screens.
struct TimelineSectionCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    var tint: Color = TimelineColor.accent
    var padding: CGFloat = 14
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: TimelineMetrics.cardRadius, style: .continuous)
                    .fill(.ultraThinMaterial)
                    .overlay {
                        RoundedRectangle(cornerRadius: TimelineMetrics.cardRadius, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [
                                        tint.opacity(colorScheme == .dark ? 0.16 : 0.105),
                                        tint.opacity(colorScheme == .dark ? 0.035 : 0.025),
                                        Color.clear
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    }
            }
            .overlay {
                RoundedRectangle(cornerRadius: TimelineMetrics.cardRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                tint.opacity(colorScheme == .dark ? 0.32 : 0.22),
                                Color.primary.opacity(colorScheme == .dark ? 0.075 : 0.045)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(color: tint.opacity(colorScheme == .dark ? 0.075 : 0.045), radius: 16, x: 0, y: 7)
    }
}

struct TimelineScreenTitle: View {
    let title: String
    var subtitle: String? = nil
    var symbol: String? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .center, spacing: 9) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(TimelineColor.auroraGradient)
                }
                Text(title)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .tracking(-0.7)
                    .foregroundStyle(.primary)
            }
            if let subtitle {
                Text(subtitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
