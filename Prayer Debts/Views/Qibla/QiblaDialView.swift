import SwiftUI

/// The dial turns with the world; the small pointer above it is where the phone points.
/// The glowing arc is the turn still left to make, and it closes as you face the Qibla.
struct QiblaDialView<Center: View>: View {
    @Environment(\.themeColors) private var colors
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.layoutDirection) private var layoutDirection

    let bearing: Double
    /// Continuous heading in degrees, or `nil` to draw a still dial with north at the top.
    let heading: Double?
    let isAligned: Bool
    @ViewBuilder let center: Center

    private let size: CGFloat = 260
    private let markerSize: CGFloat = 18

    private var glowOpacity: Double { colorScheme == .dark ? 1 : 0.45 }
    private var dialRotation: Double { -(heading ?? 0) }
    private var markerAngle: Double { bearing + dialRotation }

    var body: some View {
        ZStack {
            Circle()
                .stroke(colors.progressEmpty, lineWidth: 3.5)

            ticks
                .rotationEffect(.degrees(dialRotation))

            turnArc
                .blur(radius: 8)
                .opacity(glowOpacity)
            turnArc

            // Qibla marker: a plain square, the simplest geometry of the Kaaba
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(colors.accentGradient)
                .frame(width: markerSize, height: markerSize)
                .shadow(color: colors.accent.opacity(0.6), radius: 8)
                .offset(y: -size / 2)
                .rotationEffect(.degrees(markerAngle))

            center
                .frame(maxWidth: size * 0.62)
                .environment(\.layoutDirection, layoutDirection)
        }
        .frame(width: size, height: size)
        .overlay(alignment: .top) {
            if heading != nil {
                Image(systemName: "arrowtriangle.down.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(isAligned ? colors.accent : colors.secondaryText)
                    .offset(y: -32)
            }
        }
        // Directions in the real world don't mirror in right-to-left languages; the text does.
        .environment(\.layoutDirection, .leftToRight)
        .animation(.easeOut(duration: 0.2), value: heading)
        .animation(.easeInOut(duration: 0.5), value: isAligned)
    }

    @ViewBuilder
    private var turnArc: some View {
        let style = StrokeStyle(lineWidth: 4, lineCap: .round)
        ZStack {
            TurnArc(angle: markerAngle)
                .stroke(colors.accentGradient, style: style)
                .opacity(heading == nil || isAligned ? 0 : 1)
            Circle()
                .stroke(colors.accentGradient, style: style)
                .opacity(isAligned ? 1 : 0)
        }
    }

    private var ticks: some View {
        ZStack {
            ForEach(1..<12, id: \.self) { index in
                Capsule()
                    .fill(colors.secondaryText.opacity(index.isMultiple(of: 3) ? 0.7 : 0.35))
                    .frame(width: 1.5, height: index.isMultiple(of: 3) ? 10 : 6)
                    .offset(y: -size / 2 + 20)
                    .rotationEffect(.degrees(Double(index) * 30))
            }
            Text("N", comment: "One-letter abbreviation for north on the compass dial")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(colors.secondaryText)
                .offset(y: -size / 2 + 22)
        }
    }
}

/// Arc from the top of the circle to `angle`, always the short way round.
/// The angle stays continuous while animating and is wrapped only when drawn.
private struct TurnArc: Shape {
    var angle: Double

    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let sweep = Qibla.signedAngle(angle)
        var path = Path()
        path.addRelativeArc(
            center: CGPoint(x: rect.midX, y: rect.midY),
            radius: min(rect.width, rect.height) / 2,
            startAngle: .degrees(-90),
            delta: .degrees(sweep)
        )
        return path
    }
}
