import SwiftUI
import UIKit

enum TimelineColor {
    // Aurora: an ink-blue night canvas and a clean, cool daylight canvas.
    static let accent = Color(red: 0.39, green: 0.34, blue: 0.98)
    static let navy = Color(red: 0.025, green: 0.045, blue: 0.12)
    static let surfaceDark = Color(red: 0.055, green: 0.085, blue: 0.19)
    static let canvas = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.025, green: 0.045, blue: 0.12, alpha: 1)
            : UIColor(red: 0.955, green: 0.968, blue: 0.99, alpha: 1)
    })
    static let card = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.075, green: 0.105, blue: 0.21, alpha: 1)
            : UIColor(red: 0.985, green: 0.991, blue: 1.0, alpha: 1)
    })
    static let textSecondary = Color.secondary
    static let sky = Color(red: 0.12, green: 0.72, blue: 0.96)
    static let mint = Color(red: 0.12, green: 0.78, blue: 0.68)
    static let violet = Color(red: 0.57, green: 0.36, blue: 0.98)
    static let amber = Color(red: 1.00, green: 0.65, blue: 0.30)
    static let rose = Color(red: 0.96, green: 0.38, blue: 0.68)

    static let auroraGradient = LinearGradient(
        colors: [violet, Color(red: 0.30, green: 0.48, blue: 1.0), sky, mint],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static func event(_ category: AgendaCategory) -> Color {
        switch category {
        case .work: Color(red: 0.12, green: 0.62, blue: 0.96)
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

/// Full-screen Aurora atmosphere shared by every primary destination.
struct TimelineAuroraBackground: View {
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                TimelineColor.canvas
                Ellipse()
                    .fill(TimelineColor.violet.opacity(colorScheme == .dark ? 0.27 : 0.105))
                    .frame(width: proxy.size.width * 0.92, height: proxy.size.height * 0.30)
                    .blur(radius: colorScheme == .dark ? 90 : 82)
                    .offset(x: proxy.size.width * 0.34, y: -proxy.size.height * 0.39)
                Ellipse()
                    .fill(TimelineColor.sky.opacity(colorScheme == .dark ? 0.19 : 0.085))
                    .frame(width: proxy.size.width * 0.92, height: proxy.size.height * 0.34)
                    .blur(radius: colorScheme == .dark ? 100 : 88)
                    .offset(x: -proxy.size.width * 0.34, y: -proxy.size.height * 0.02)
                Ellipse()
                    .fill(TimelineColor.mint.opacity(colorScheme == .dark ? 0.13 : 0.065))
                    .frame(width: proxy.size.width * 0.90, height: proxy.size.height * 0.26)
                    .blur(radius: 92)
                    .offset(x: proxy.size.width * 0.28, y: proxy.size.height * 0.34)
                if colorScheme == .dark {
                    LinearGradient(
                        colors: [.clear, TimelineColor.navy.opacity(0.35)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .ignoresSafeArea()
        }
        .accessibilityHidden(true)
    }
}

/// Translucent surface with a subtle aurora edge and controlled depth.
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
                                        tint.opacity(colorScheme == .dark ? 0.22 : 0.105),
                                        tint.opacity(colorScheme == .dark ? 0.075 : 0.035),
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
                                tint.opacity(colorScheme == .dark ? 0.42 : 0.24),
                                Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.055)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(
                color: (colorScheme == .dark ? .black : tint).opacity(colorScheme == .dark ? 0.22 : 0.075),
                radius: colorScheme == .dark ? 22 : 17,
                x: 0,
                y: colorScheme == .dark ? 10 : 7
            )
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
