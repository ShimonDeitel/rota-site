import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var model: AppModel
    @EnvironmentObject private var store: Store

    @State private var showSettings = false
    @State private var showPaywall = false
    @State private var showCreateWheel = false
    @State private var showAddMember = false
    @State private var showAddChore = false
    @State private var showSpin = false
    @State private var showHistory = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    header

                    if let wheel = model.selectedWheel {
                        wheelSwitcher
                        membersSection(wheel)
                        choresSection(wheel)
                        spinButton(wheel)
                        historyLink(wheel)

                        if !store.isPro {
                            Text("Free plan: 1 wheel, up to 3 members, up to 3 chores.")
                                .font(.footnote)
                                .foregroundStyle(RotaColor.inkMuted)
                                .multilineTextAlignment(.center)
                        }
                    } else {
                        emptyState
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 30)
            }
            .background(RotaColor.canvas.ignoresSafeArea())
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                }
            }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .sheet(isPresented: $showPaywall) { PaywallView() }
            .sheet(isPresented: $showCreateWheel) { CreateWheelSheet() }
            .sheet(isPresented: $showAddMember) {
                if let wheel = model.selectedWheel { AddMemberSheet(wheel: wheel) }
            }
            .sheet(isPresented: $showAddChore) {
                if let wheel = model.selectedWheel { AddChoreSheet(wheel: wheel) }
            }
            .fullScreenCover(isPresented: $showSpin) {
                if let wheel = model.selectedWheel { SpinView(wheel: wheel) }
            }
            .navigationDestination(isPresented: $showHistory) {
                if let wheel = model.selectedWheel { HistoryView(wheel: wheel) }
            }
        }
        .tint(RotaColor.chalkCoral)
    }

    private var header: some View {
        VStack(spacing: 8) {
            Image(systemName: "arrow.triangle.2.circlepath.circle.fill")
                .font(.system(size: 36, weight: .semibold))
                .foregroundStyle(RotaColor.chalkCoral)
            Text("Rota").font(RotaFont.title(30)).foregroundStyle(RotaColor.ink)
            Text("Fair chores, on a schedule.")
                .font(.subheadline)
                .foregroundStyle(RotaColor.inkMuted)
        }
        .padding(.top, 12)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "arrow.triangle.2.circlepath.circle")
                .font(.system(size: 44, weight: .semibold))
                .foregroundStyle(RotaColor.chalkCoral)
            Text("No wheel yet").font(RotaFont.headline(18)).foregroundStyle(RotaColor.ink)
            Text("Create a wheel, add your household's members and chores, then spin to assign them fairly.")
                .font(.subheadline)
                .foregroundStyle(RotaColor.inkMuted)
                .multilineTextAlignment(.center)
            Button {
                Haptics.tap()
                showCreateWheel = true
            } label: {
                Label("Create Your First Wheel", systemImage: "plus.circle.fill").frame(maxWidth: .infinity)
            }
            .prominentCoralButton()
        }
        .padding(.top, 40)
    }

    @ViewBuilder
    private var wheelSwitcher: some View {
        let all = model.wheels()
        if all.count > 1 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(all, id: \.id) { wheel in
                        let isSelected = model.selectedWheel?.id == wheel.id
                        Button {
                            Haptics.click()
                            model.selectWheel(wheel)
                        } label: {
                            Text(wheel.name)
                                .font(RotaFont.tag(13))
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .background(
                                    isSelected ? AnyShapeStyle(RotaColor.chalkCoral) : AnyShapeStyle(RotaColor.panel),
                                    in: Capsule()
                                )
                                .foregroundStyle(isSelected ? .white : RotaColor.ink)
                                .overlay(Capsule().strokeBorder(RotaColor.hairline, lineWidth: isSelected ? 0 : 1))
                        }
                        .buttonStyle(.plain)
                    }
                    Button {
                        Haptics.tap()
                        if model.canAddWheel(isPro: store.isPro) { showCreateWheel = true } else { showPaywall = true }
                    } label: {
                        Image(systemName: "plus.circle.fill").foregroundStyle(RotaColor.chalkCoral)
                    }
                }
            }
        }
    }

    private func membersSection(_ wheel: Wheel) -> some View {
        ChalkCard {
            HStack {
                Text("MEMBERS").font(RotaFont.caption()).foregroundStyle(RotaColor.inkMuted).tracking(1.2)
                Spacer()
                Button {
                    Haptics.tap()
                    if model.canAddMember(to: wheel, isPro: store.isPro) { showAddMember = true } else { showPaywall = true }
                } label: {
                    Image(systemName: "plus.circle.fill").foregroundStyle(RotaColor.chalkCoral)
                }
            }
            if wheel.members.isEmpty {
                Text("No members yet.").font(.footnote).foregroundStyle(RotaColor.inkMuted)
            } else {
                ForEach(wheel.members.sorted(by: { $0.createdAt < $1.createdAt }), id: \.id) { member in
                    ListItemRow(title: member.name, colorTag: member.colorTag) {
                        Haptics.warning()
                        model.removeMember(member)
                    }
                }
            }
        }
    }

    private func choresSection(_ wheel: Wheel) -> some View {
        ChalkCard {
            HStack {
                Text("CHORES").font(RotaFont.caption()).foregroundStyle(RotaColor.inkMuted).tracking(1.2)
                Spacer()
                Button {
                    Haptics.tap()
                    if model.canAddChore(to: wheel, isPro: store.isPro) { showAddChore = true } else { showPaywall = true }
                } label: {
                    Image(systemName: "plus.circle.fill").foregroundStyle(RotaColor.chalkCoral)
                }
            }
            if wheel.chores.isEmpty {
                Text("No chores yet.").font(.footnote).foregroundStyle(RotaColor.inkMuted)
            } else {
                ForEach(wheel.chores.sorted(by: { $0.createdAt < $1.createdAt }), id: \.id) { chore in
                    ListItemRow(title: chore.name) {
                        Haptics.warning()
                        model.removeChore(chore)
                    }
                }
            }
        }
    }

    private func spinButton(_ wheel: Wheel) -> some View {
        let ready = !wheel.members.isEmpty && !wheel.chores.isEmpty
        return VStack(spacing: 8) {
            Button {
                Haptics.tap()
                showSpin = true
            } label: {
                Label("Spin for \(wheel.period.spinButtonNoun)", systemImage: "arrow.clockwise.circle.fill")
                    .frame(maxWidth: .infinity)
            }
            .prominentCoralButton()
            .disabled(!ready)

            if !ready {
                Text("Add at least one member and one chore to spin.")
                    .font(.footnote)
                    .foregroundStyle(RotaColor.inkMuted)
            }
        }
    }

    private func historyLink(_ wheel: Wheel) -> some View {
        Button {
            Haptics.click()
            showHistory = true
        } label: {
            Label("History & Streaks", systemImage: "clock.arrow.circlepath").frame(maxWidth: .infinity)
        }
        .chalkPanelButton()
    }
}

/// Small sheet to name a wheel and pick its period.
private struct CreateWheelSheet: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var period: Period = .weekly

    var body: some View {
        NavigationStack {
            Form {
                Section("Wheel Name") {
                    TextField("e.g. Household", text: $name)
                }
                Section("Period") {
                    Picker("Period", selection: $period) {
                        ForEach(Period.allCases) { Text($0.label).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .navigationTitle("New Wheel")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Create") {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        model.createWheel(name: trimmed, period: period)
                        Haptics.success()
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

/// Small sheet to name a new member.
private struct AddMemberSheet: View {
    let wheel: Wheel
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name)
            }
            .navigationTitle("Add Member")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        model.addMember(to: wheel, name: trimmed)
                        Haptics.click()
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}

/// Small sheet to name a new chore.
private struct AddChoreSheet: View {
    let wheel: Wheel
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name)
            }
            .navigationTitle("Add Chore")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        model.addChore(to: wheel, name: trimmed)
                        Haptics.click()
                        dismiss()
                    }
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
