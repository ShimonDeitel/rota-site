import SwiftUI

struct HistoryView: View {
    let wheel: Wheel
    @EnvironmentObject private var model: AppModel

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateStyle = .medium
        return f
    }()

    private var members: [Member] { wheel.members.sorted(by: { $0.createdAt < $1.createdAt }) }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                streakSection
                periodsSection
            }
            .padding(16)
        }
        .background(RotaColor.canvas.ignoresSafeArea())
        .navigationTitle("History")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private var streakSection: some View {
        if !members.isEmpty {
            ChalkCard {
                Text("STREAKS").font(RotaFont.caption()).foregroundStyle(RotaColor.inkMuted).tracking(1.2)
                ForEach(members, id: \.id) { member in
                    HStack {
                        MemberChip(name: member.name, colorTag: member.colorTag)
                        Spacer()
                        StreakBadge(count: model.streak(for: member))
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var periodsSection: some View {
        let periods = model.periods(for: wheel)
        if periods.isEmpty {
            VStack(spacing: 10) {
                Image(systemName: "clock.arrow.circlepath")
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundStyle(RotaColor.inkMuted)
                Text("No spins yet.").font(.subheadline).foregroundStyle(RotaColor.inkMuted)
            }
            .padding(.top, 40)
        } else {
            ForEach(periods, id: \.date) { period in
                ChalkCard {
                    Text(Self.dateFormatter.string(from: period.date).uppercased())
                        .font(RotaFont.caption())
                        .foregroundStyle(RotaColor.inkMuted)
                        .tracking(1.0)
                    ForEach(period.assignments, id: \.chore?.id) { assignment in
                        if let chore = assignment.chore, let member = assignment.member {
                            ChoreRow(
                                choreName: chore.name,
                                memberName: member.name,
                                colorTag: member.colorTag,
                                completed: assignment.completedAt != nil
                            ) {
                                Haptics.click()
                                model.toggleCompleted(assignment)
                            }
                        }
                    }
                }
            }
        }
    }
}
