import SwiftUI

/// The signature moment: a real prize wheel that spins once per chore and lands on that
/// chore's fairly-computed assignee, ticking a haptic on every landing.
struct SpinView: View {
    let wheel: Wheel
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss

    @State private var rotation: Double = 0
    @State private var results: [Assignment] = []
    @State private var revealItems: [RevealItem] = []
    @State private var revealedCount = 0
    @State private var isSpinning = false
    @State private var finished = false

    /// Fixed, stable ordering shared between the rendered wedges and the spin-target math.
    private var wheelMembers: [Member] { wheel.members.sorted(by: { $0.createdAt < $1.createdAt }) }

    private struct RevealItem: Identifiable {
        let id = UUID()
        let choreName: String
        let memberName: String
        let colorTag: Int
    }

    var body: some View {
        ZStack {
            RotaColor.canvas.ignoresSafeArea()
            VStack(spacing: 20) {
                header
                wheelStack
                ScrollView {
                    revealList
                }
                Spacer(minLength: 0)
                footerButton
            }
            .padding()
        }
        .overlay(alignment: .topTrailing) {
            Button { dismiss() } label: {
                Image(systemName: "xmark.circle.fill").font(.title2)
                    .foregroundStyle(RotaColor.inkMuted).padding()
            }
            .disabled(isSpinning)
            .accessibilityLabel("Close")
        }
    }

    private var header: some View {
        VStack(spacing: 4) {
            Text(wheel.name).font(RotaFont.title(24)).foregroundStyle(RotaColor.ink)
            Text(finished ? "All set for \(wheel.period.spinButtonNoun.lowercased())!" : "Spin to assign \(wheel.period.spinButtonNoun.lowercased())'s chores")
                .font(.subheadline)
                .foregroundStyle(RotaColor.inkMuted)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 12)
    }

    private var wheelStack: some View {
        ZStack {
            ZStack {
                ForEach(Array(wheelMembers.enumerated()), id: \.element.id) { index, member in
                    WheelSliceView(
                        index: index,
                        count: wheelMembers.count,
                        color: RotaColor.wedge(member.colorTag),
                        label: member.name
                    )
                }
                Circle().fill(RotaColor.panel).frame(width: 34, height: 34)
                Circle().strokeBorder(RotaColor.hairline, lineWidth: 2).frame(width: 34, height: 34)
            }
            .frame(width: 260, height: 260)
            .rotationEffect(.degrees(rotation))
            .shadow(color: .black.opacity(0.18), radius: 10, y: 6)

            Image(systemName: "arrowtriangle.down.fill")
                .font(.system(size: 24))
                .foregroundStyle(RotaColor.chalkYellow)
                .offset(y: -142)
        }
        .frame(height: 300)
    }

    @ViewBuilder
    private var revealList: some View {
        if revealedCount > 0 {
            VStack(spacing: 8) {
                ForEach(revealItems.prefix(revealedCount)) { item in
                    ChoreRow(choreName: item.choreName, memberName: item.memberName, colorTag: item.colorTag, completed: false) {}
                        .allowsHitTesting(false)
                }
            }
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }

    private var footerButton: some View {
        Group {
            if finished {
                Button("Done") {
                    Haptics.tap()
                    dismiss()
                }
                .prominentCoralButton()
            } else {
                Button {
                    Haptics.tap()
                    startSpin()
                } label: {
                    Label(isSpinning ? "Spinning…" : "Spin the Wheel", systemImage: "arrow.clockwise")
                        .frame(maxWidth: .infinity)
                }
                .prominentCoralButton()
                .disabled(isSpinning || wheel.members.isEmpty || wheel.chores.isEmpty)
            }
        }
    }

    private func startSpin() {
        guard !isSpinning else { return }
        isSpinning = true
        revealedCount = 0

        let created = model.spin(for: wheel)
        results = created
        revealItems = created.compactMap { assignment in
            guard let chore = assignment.chore, let member = assignment.member else { return nil }
            return RevealItem(choreName: chore.name, memberName: member.name, colorTag: member.colorTag)
        }

        guard !results.isEmpty else {
            isSpinning = false
            finished = true
            return
        }

        Task { await runSequentialReveal() }
    }

    private func runSequentialReveal() async {
        for assignment in results {
            guard let member = assignment.member,
                  let index = wheelMembers.firstIndex(where: { $0.id == member.id }) else { continue }
            await spin(toMemberIndex: index)
            Haptics.tap()
            withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) {
                revealedCount += 1
            }
            try? await Task.sleep(nanoseconds: 650_000_000)
        }
        isSpinning = false
        withAnimation { finished = true }
        Haptics.success()
    }

    /// Spins the wheel through several extra full turns and lands exactly on `index`'s wedge
    /// under the fixed top pointer, using a fast-then-decelerate timing curve.
    private func spin(toMemberIndex index: Int) async {
        let count = max(wheelMembers.count, 1)
        let sliceAngle = 360.0 / Double(count)
        // Wedge `index` spans [-90 + index*sliceAngle, -90 + (index+1)*sliceAngle]; its middle
        // needs to land at the pointer, which sits at the wheel's un-rotated -90° (12 o'clock).
        let wedgeMidAngle = -90 + (Double(index) + 0.5) * sliceAngle
        let targetWithinCircle = -wedgeMidAngle

        let currentMod = rotation.truncatingRemainder(dividingBy: 360)
        let deltaToTarget = ((targetWithinCircle - currentMod).truncatingRemainder(dividingBy: 360) + 360)
            .truncatingRemainder(dividingBy: 360)
        let extraSpins = Double(Int.random(in: 4...6)) * 360
        let newRotation = rotation + extraSpins + deltaToTarget

        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            withAnimation(.timingCurve(0.13, 0.9, 0.23, 1, duration: 2.0), completionCriteria: .logicallyComplete) {
                rotation = newRotation
            } completion: {
                continuation.resume()
            }
        }
    }
}
