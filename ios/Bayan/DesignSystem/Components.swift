import SwiftUI

extension Font {
    /// Interface typeface. Scales with the reader's preferred text size.
    static func tajawal(_ size: CGFloat, bold: Bool = false, relativeTo style: TextStyle = .body) -> Font {
        .custom(bold ? "Tajawal-Bold" : "Tajawal-Regular", size: size, relativeTo: style)
    }

    /// Vocalised Quranic text outside the mushaf page.
    static func quranic(_ size: CGFloat) -> Font {
        .custom("AmiriQuran-Regular", size: size, relativeTo: .body)
    }
}

// MARK: - Surfaces

private struct CardModifier: ViewModifier {
    @Environment(\.palette) private var palette
    var padding: CGFloat

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.surface, in: .rect(cornerRadius: 22, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(palette.border.opacity(0.7))
            }
            .shadow(color: .black.opacity(palette.isNight ? 0 : 0.05), radius: 12, y: 5)
    }
}

extension View {
    func card(padding: CGFloat = 18) -> some View { modifier(CardModifier(padding: padding)) }

    /// Background, tint and typeface shared by every sheet and pushed screen.
    func screenStyle(_ palette: Palette) -> some View {
        self
            .scrollContentBackground(.hidden)
            .background(palette.background.ignoresSafeArea())
            .toolbarBackground(palette.bar, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
            .foregroundStyle(palette.text)
            .tint(palette.accent)
            .font(.tajawal(16))
    }
}

/// A faint lattice of eight-pointed stars behind the home screen.
struct StarPattern: View {
    @Environment(\.palette) private var palette

    var body: some View {
        Canvas { context, size in
            let cell: CGFloat = 74
            let radius = cell * 0.36
            var path = Path()
            for row in 0...Int(size.height / cell) + 1 {
                for column in 0...Int(size.width / cell) + 1 {
                    let shift = row.isMultiple(of: 2) ? 0 : cell / 2
                    path.addPath(Self.star(
                        center: CGPoint(x: CGFloat(column) * cell + shift, y: CGFloat(row) * cell), radius: radius
                    ))
                }
            }
            context.stroke(path, with: .color(palette.accent.opacity(palette.isNight ? 0.1 : 0.13)), lineWidth: 0.8)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    /// Two overlaid squares, the khatim star.
    private static func star(center: CGPoint, radius: CGFloat) -> Path {
        var path = Path()
        for turn in [0, CGFloat.pi / 4] {
            let corners = (0..<4).map { corner -> CGPoint in
                let angle = turn + CGFloat(corner) * .pi / 2
                return CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
            }
            path.addLines(corners)
            path.closeSubpath()
        }
        return path
    }
}

// MARK: - Buttons

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.palette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.tajawal(18, bold: true))
            .foregroundStyle(palette.onStrong)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(
                LinearGradient(colors: [palette.strong, palette.strongEnd], startPoint: .top, endPoint: .bottom),
                in: .rect(cornerRadius: 17, style: .continuous)
            )
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.palette) private var palette
    var isDestructive = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.tajawal(16, bold: true))
            .foregroundStyle(isDestructive ? palette.danger : palette.text)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(
                isDestructive ? palette.danger.opacity(0.1) : palette.accentSoft,
                in: .rect(cornerRadius: 15, style: .continuous)
            )
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

/// Dims and shrinks any content slightly while pressed.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(.rect)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// A round icon button, at least 44 points in size.
struct CircleIcon: View {
    @Environment(\.palette) private var palette
    let systemName: String
    var isActive = false
    /// Smaller, for the reader's bars, where every point goes to the page.
    var compact = false

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: compact ? 14 : 16, weight: .semibold))
            .foregroundStyle(isActive ? palette.onStrong : palette.text)
            .frame(width: compact ? 32 : 38, height: compact ? 32 : 38)
            .background(isActive ? palette.strong : palette.surface, in: .circle)
            .overlay { Circle().strokeBorder(palette.border) }
            .frame(width: 44, height: compact ? 36 : 44)
            .contentShape(.rect)
    }
}

struct CloseToolbar: ToolbarContent {
    let action: () -> Void

    var body: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("إغلاق", action: action).font(.tajawal(16, bold: true))
        }
    }
}

// MARK: - Progress

struct ProgressRing: View {
    @Environment(\.palette) private var palette
    let progress: Double
    var lineWidth: CGFloat = 8

    var body: some View {
        ZStack {
            Circle().stroke(palette.accentSoft, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(1, max(0, progress)))
                .stroke(palette.accent, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.6), value: progress)
        }
        .padding(lineWidth / 2)
        .accessibilityHidden(true)
    }
}

/// An open mushaf with the page number on the leaf it is printed on: odd pages
/// on the right, even pages on the left.
struct OpenMushafIcon: View {
    @Environment(\.palette) private var palette
    let page: Int

    var body: some View {
        let isRight = !page.isMultiple(of: 2)
        ZStack {
            leaf(isRight: false).fill(isRight ? palette.bar : palette.surface)
            leaf(isRight: true).fill(isRight ? palette.surface : palette.bar)
            leaf(isRight: false).stroke(palette.accent, style: StrokeStyle(lineWidth: 1.4, lineJoin: .round))
            leaf(isRight: true).stroke(palette.accent, style: StrokeStyle(lineWidth: 1.4, lineJoin: .round))
            Text(page.arabic)
                .font(.custom("Tajawal-Bold", fixedSize: 13))
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .frame(width: 28)
                .offset(x: isRight ? 16 : -16, y: 1)
        }
        .frame(width: 68, height: 30)
        // The drawing is physical: it must not mirror with the interface.
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("الصفحة \(page.arabic)")
        .accessibilityIdentifier("page-indicator")
    }

    private func leaf(isRight: Bool) -> Path {
        Path { path in
            let x: (CGFloat) -> CGFloat = { isRight ? 34 + $0 : 34 - $0 }
            path.move(to: CGPoint(x: x(0), y: 6))
            path.addCurve(
                to: CGPoint(x: x(29), y: 4),
                control1: CGPoint(x: x(7), y: 1.5), control2: CGPoint(x: x(18), y: 1.5)
            )
            path.addLine(to: CGPoint(x: x(29), y: 25))
            path.addCurve(
                to: CGPoint(x: x(0), y: 28),
                control1: CGPoint(x: x(18), y: 22.5), control2: CGPoint(x: x(7), y: 23)
            )
            path.closeSubpath()
        }
    }
}

// MARK: - Messages

struct EmptyMessage: View {
    @Environment(\.palette) private var palette
    let icon: String
    let title: String
    var detail: String?

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 38, weight: .light)).foregroundStyle(palette.accent)
            Text(title).font(.tajawal(18, bold: true))
            if let detail {
                Text(detail).font(.tajawal(15)).foregroundStyle(palette.muted).multilineTextAlignment(.center)
            }
        }
        .padding(32)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
