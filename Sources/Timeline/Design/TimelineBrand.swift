import SwiftUI

struct TimelineBrandMark: View {
    var size: CGFloat = 38

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.30, style: .continuous)
                .fill(TimelineColor.auroraGradient)
            RoundedRectangle(cornerRadius: size * 0.23, style: .continuous)
                .fill(.ultraThinMaterial)
                .padding(size * 0.10)
            Image(systemName: "calendar")
                .font(.system(size: size * 0.48, weight: .medium, design: .rounded))
                .foregroundStyle(.white)
                .overlay(alignment: .bottom) {
                    HStack(spacing: size * 0.075) {
                        ForEach(0..<3, id: \.self) { _ in
                            Circle()
                                .fill(.white.opacity(0.95))
                                .frame(width: size * 0.065, height: size * 0.065)
                        }
                    }
                    .offset(y: -size * 0.17)
                }
        }
        .frame(width: size, height: size)
        .shadow(color: TimelineColor.violet.opacity(0.24), radius: size * 0.22, x: 0, y: size * 0.10)
        .accessibilityHidden(true)
    }
}

struct TimelineBrandLockup: View {
    var markSize: CGFloat = 38

    var body: some View {
        HStack(spacing: 10) {
            TimelineBrandMark(size: markSize)
            Text("TIMELINE")
                .font(.system(size: markSize * 0.53, weight: .bold, design: .rounded))
                .tracking(markSize * 0.085)
                .foregroundStyle(.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("TIMELINE")
    }
}
