import SwiftUI

enum TimelineColor {
    static let accent = Color(red: 0.16, green: 0.42, blue: 0.94)
    static let navy = Color(red: 0.035, green: 0.055, blue: 0.105)
    static let surfaceDark = Color(red: 0.075, green: 0.095, blue: 0.15)
    static let canvas = Color(uiColor: .systemGroupedBackground)
    static let card = Color(uiColor: .secondarySystemGroupedBackground)
    static let textSecondary = Color.secondary
    static let sky = Color(red: 0.20, green: 0.62, blue: 0.94)
    static let mint = Color(red: 0.16, green: 0.68, blue: 0.55)
    static let violet = Color(red: 0.55, green: 0.43, blue: 0.91)
    static let amber = Color(red: 0.94, green: 0.62, blue: 0.22)
    static let rose = Color(red: 0.91, green: 0.38, blue: 0.53)

    static func event(_ category: AgendaCategory) -> Color {
        switch category {
        case .work: Color(red: 0.16, green: 0.43, blue: 0.83)
        case .focus: Color(red: 0.57, green: 0.30, blue: 0.78)
        case .family: Color(red: 0.88, green: 0.28, blue: 0.53)
        case .personal: Color(red: 0.91, green: 0.61, blue: 0.16)
        case .health: Color(red: 0.20, green: 0.65, blue: 0.40)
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
    static let cardRadius: CGFloat = 13
    static let cardSpacing: CGFloat = 9
    static let dateTileRadius: CGFloat = 12
}


/// A consistent, lightly tinted container for major TIMELINE sections.
struct TimelineSectionCard<Content: View>: View {
    var tint: Color = TimelineColor.accent
    var padding: CGFloat = 14
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                tint.opacity(0.075),
                                Color(uiColor: .secondarySystemGroupedBackground).opacity(0.96),
                                Color(uiColor: .secondarySystemGroupedBackground)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(tint.opacity(0.14), lineWidth: 1)
            }
    }
}
