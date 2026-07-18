import SwiftUI
import UIKit

enum Haptics {
    static func tap() { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func soft() { UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
    static func click() { UISelectionFeedbackGenerator().selectionChanged() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func warning() { UINotificationFeedbackGenerator().notificationOccurred(.warning) }
}

/// Primary CTA — a solid chalk-coral bar.
struct FilledCoralButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(RotaFont.headline())
            .foregroundStyle(.white)
            .padding(.vertical, 13)
            .padding(.horizontal, 22)
            .frame(maxWidth: .infinity)
            .background(RotaColor.chalkCoral, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

/// Secondary — a chalkboard panel button with a hairline edge.
struct ChalkPanelButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(RotaFont.headline(15))
            .foregroundStyle(RotaColor.ink)
            .padding(.vertical, 12)
            .padding(.horizontal, 18)
            .background(RotaColor.panel, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(RotaColor.hairline, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.7 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

extension View {
    func prominentCoralButton() -> some View { buttonStyle(FilledCoralButtonStyle()) }
    func chalkPanelButton() -> some View { buttonStyle(ChalkPanelButtonStyle()) }
}

/// A grouped "chalk card" container for sections on Home/History.
struct ChalkCard<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 14) { content }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RotaColor.panel, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(RotaColor.hairline, lineWidth: 1)
            )
    }
}

/// A member's wedge color + name — the small chip used everywhere a member is referenced.
struct MemberChip: View {
    let name: String
    let colorTag: Int

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(RotaColor.wedge(colorTag)).frame(width: 10, height: 10)
            Text(name).font(RotaFont.tag(13)).foregroundStyle(RotaColor.ink)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(RotaColor.canvas, in: Capsule())
        .overlay(Capsule().strokeBorder(RotaColor.hairline, lineWidth: 1))
    }
}

/// Consecutive-periods-fully-done streak badge, shown per member in History.
struct StreakBadge: View {
    let count: Int

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill")
                .font(.system(size: 12, weight: .semibold))
            Text("\(count)")
                .font(RotaFont.value(14))
        }
        .foregroundStyle(count > 0 ? RotaColor.chalkCoral : RotaColor.inkMuted)
    }
}

/// A named row with a colored dot and a trailing delete button — the member/chore list rows
/// on Home.
struct ListItemRow: View {
    let title: String
    var colorTag: Int?
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            if let colorTag {
                Circle().fill(RotaColor.wedge(colorTag)).frame(width: 12, height: 12)
            }
            Text(title).font(RotaFont.body()).foregroundStyle(RotaColor.ink)
            Spacer()
            Button(action: onDelete) {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(RotaColor.inkMuted)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(RotaColor.canvas, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(RotaColor.hairline, lineWidth: 1)
        )
    }
}

/// One chore's assignment for a period: chore name, the assigned member's chip, and a
/// tap-to-toggle completion checkmark. Used in both History and the post-spin summary.
struct ChoreRow: View {
    let choreName: String
    let memberName: String
    let colorTag: Int
    let completed: Bool
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text(choreName).font(RotaFont.headline(15)).foregroundStyle(RotaColor.ink)
                MemberChip(name: memberName, colorTag: colorTag)
            }
            Spacer(minLength: 8)
            Button(action: onToggle) {
                Image(systemName: completed ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(completed ? RotaColor.chalkCoral : RotaColor.inkMuted)
            }
            .buttonStyle(.plain)
        }
        .padding(14)
        .background(RotaColor.panel, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(RotaColor.hairline, lineWidth: 1)
        )
    }
}

/// One pie-slice-shaped wedge, drawn from `startAngle` to `endAngle` (both measured the way
/// `Path.addArc` does: 0° at 3 o'clock, increasing clockwise on screen).
struct WheelSlice: Shape {
    let startAngle: Angle
    let endAngle: Angle

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        var path = Path()
        path.move(to: center)
        path.addArc(center: center, radius: radius, startAngle: startAngle, endAngle: endAngle, clockwise: false)
        path.closeSubpath()
        return path
    }
}

/// One colored, labeled wedge of the spinning wheel — `index` of `count` equal slices,
/// starting at 12 o'clock. The whole wheel (all its slices) rotates together via a single
/// `.rotationEffect` applied by the parent in `SpinView`.
struct WheelSliceView: View {
    let index: Int
    let count: Int
    let color: Color
    let label: String

    private var startAngle: Angle { .degrees(-90 + Double(index) / Double(count) * 360) }
    private var endAngle: Angle { .degrees(-90 + Double(index + 1) / Double(count) * 360) }
    private var midAngle: Angle { .degrees((startAngle.degrees + endAngle.degrees) / 2) }

    var body: some View {
        GeometryReader { proxy in
            let radius = min(proxy.size.width, proxy.size.height) / 2
            ZStack {
                WheelSlice(startAngle: startAngle, endAngle: endAngle).fill(color)
                WheelSlice(startAngle: startAngle, endAngle: endAngle)
                    .stroke(RotaColor.panel, lineWidth: 3)
                labelView(radius: radius)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private func labelView(radius: CGFloat) -> some View {
        let offsetX: CGFloat = cos(midAngle.radians) * radius * 0.58
        let offsetY: CGFloat = sin(midAngle.radians) * radius * 0.58
        return Text(label)
            .font(RotaFont.tag(12))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .frame(width: radius * 0.6)
            .rotationEffect(midAngle + .degrees(90))
            .offset(x: offsetX, y: offsetY)
    }
}
