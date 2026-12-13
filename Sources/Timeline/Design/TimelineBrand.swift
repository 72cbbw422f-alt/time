import SwiftUI

struct TimelineBrandMark: View {
    var size: CGFloat = 38

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(Color(red: 0.91, green: 0.94, blue: 1))
            RoundedRectangle(cornerRadius: size * 0.19, style: .continuous)
                .fill(TimelineColor.accent)
                .frame(width: size * 0.70, height: size * 0.70)
            VStack(spacing: size * 0.075) {
                HStack(spacing: size * 0.075) {
                    ForEach(0..<3, id: \.self) { _ in
                        Circle().fill(.white).frame(width: size * 0.075)
                    }
                }
                HStack(spacing: size * 0.075) {
                    ForEach(0..<3, id: \.self) { _ in
                        Circle().fill(.white).frame(width: size * 0.075)
                    }
                }
                HStack(spacing: size * 0.075) {
                    ForEach(0..<3, id: \.self) { _ in
                        Circle().fill(.white).frame(width: size * 0.075)
                    }
                }
            }
            .frame(width: size * 0.42, height: size * 0.39)
        }
        .frame(width: size, height: size)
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
