import Foundation
import SwiftData
import SwiftUI

/// App state: owns the SwiftData store (wheels/members/chores/assignments), CRUD for all of
/// them, and drives the pure `RotationEngine` to compute + persist each period's assignments.
/// Pro itself is always read live from `Store` — never persisted here.
@MainActor
final class AppModel: ObservableObject {
    let container: ModelContainer
    weak var store: Store?

    static let freeMaxWheels = 1
    static let freeMaxMembers = 3
    static let freeMaxChores = 3

    private static let selectedWheelKey = "rota.selectedWheelID"

    @Published var selectedWheelIDString: String? {
        didSet { UserDefaults.standard.set(selectedWheelIDString, forKey: Self.selectedWheelKey) }
    }

    init(container: ModelContainer) {
        self.container = container
        self.selectedWheelIDString = UserDefaults.standard.string(forKey: Self.selectedWheelKey)
    }

    static func makeContainer() -> ModelContainer {
        let schema = Schema([Wheel.self, Member.self, Chore.self, Assignment.self])
        let local = ModelConfiguration(schema: schema)
        if let c = try? ModelContainer(for: schema, configurations: local) { return c }
        let mem = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return try! ModelContainer(for: schema, configurations: mem)
    }

    // MARK: Wheels

    func wheels() -> [Wheel] {
        var descriptor = FetchDescriptor<Wheel>()
        descriptor.sortBy = [SortDescriptor(\.createdAt, order: .forward)]
        return (try? container.mainContext.fetch(descriptor)) ?? []
    }

    /// The wheel Home/Spin/History operate on: the remembered selection if it still exists,
    /// otherwise the oldest wheel, otherwise nil (first-launch empty state).
    var selectedWheel: Wheel? {
        let all = wheels()
        if let idString = selectedWheelIDString, let match = all.first(where: { $0.id.uuidString == idString }) {
            return match
        }
        return all.first
    }

    func canAddWheel(isPro: Bool) -> Bool {
        isPro || wheels().count < Self.freeMaxWheels
    }

    @discardableResult
    func createWheel(name: String, period: Period) -> Wheel {
        let wheel = Wheel(name: name.trimmingCharacters(in: .whitespacesAndNewlines), period: period)
        container.mainContext.insert(wheel)
        try? container.mainContext.save()
        selectedWheelIDString = wheel.id.uuidString
        objectWillChange.send()
        return wheel
    }

    func selectWheel(_ wheel: Wheel) {
        selectedWheelIDString = wheel.id.uuidString
    }

    func deleteWheel(_ wheel: Wheel) {
        if selectedWheelIDString == wheel.id.uuidString { selectedWheelIDString = nil }
        container.mainContext.delete(wheel)
        try? container.mainContext.save()
        objectWillChange.send()
    }

    // MARK: Members

    func canAddMember(to wheel: Wheel, isPro: Bool) -> Bool {
        isPro || wheel.members.count < Self.freeMaxMembers
    }

    /// Picks the lowest wedge-palette index not already in use on this wheel, so members get
    /// distinct colors until the palette (8 hues) runs out, then cycles.
    private func nextColorTag(for wheel: Wheel) -> Int {
        let used = Set(wheel.members.map { $0.colorTag })
        for candidate in 0..<RotaColor.wedgePalette.count where !used.contains(candidate) {
            return candidate
        }
        return wheel.members.count % RotaColor.wedgePalette.count
    }

    @discardableResult
    func addMember(to wheel: Wheel, name: String) -> Member {
        let member = Member(name: name.trimmingCharacters(in: .whitespacesAndNewlines), colorTag: nextColorTag(for: wheel))
        member.wheel = wheel
        container.mainContext.insert(member)
        try? container.mainContext.save()
        objectWillChange.send()
        return member
    }

    func removeMember(_ member: Member) {
        container.mainContext.delete(member)
        try? container.mainContext.save()
        objectWillChange.send()
    }

    // MARK: Chores

    func canAddChore(to wheel: Wheel, isPro: Bool) -> Bool {
        isPro || wheel.chores.count < Self.freeMaxChores
    }

    @discardableResult
    func addChore(to wheel: Wheel, name: String) -> Chore {
        let chore = Chore(name: name.trimmingCharacters(in: .whitespacesAndNewlines))
        chore.wheel = wheel
        container.mainContext.insert(chore)
        try? container.mainContext.save()
        objectWillChange.send()
        return chore
    }

    func removeChore(_ chore: Chore) {
        container.mainContext.delete(chore)
        try? container.mainContext.save()
        objectWillChange.send()
    }

    // MARK: Spin / rotation

    /// The date the NEXT period should start: the previous latest period's start plus the
    /// wheel's period length, or today if the wheel has never spun.
    func nextPeriodStart(for wheel: Wheel) -> Date {
        let calendar = Calendar.current
        guard let latest = wheel.assignments.map({ $0.periodStartDate }).max() else {
            return calendar.startOfDay(for: .now)
        }
        return calendar.date(byAdding: .day, value: wheel.period.days, to: latest) ?? .now
    }

    /// Computes and persists a fresh period's assignments for `wheel` via `RotationEngine`,
    /// returning the newly created rows for the Spin screen to reveal one at a time.
    @discardableResult
    func spin(for wheel: Wheel) -> [Assignment] {
        let members = wheel.members
        let chores = wheel.chores
        guard !members.isEmpty, !chores.isEmpty else { return [] }

        let memberIDs = members.map { $0.id.uuidString }
        let choreIDs = chores.map { $0.id.uuidString }
        let history = wheel.assignments.map { assignment in
            AssignmentRecord(
                memberID: assignment.member?.id.uuidString ?? "",
                choreID: assignment.chore?.id.uuidString ?? "",
                periodStartDate: assignment.periodStartDate,
                completedAt: assignment.completedAt
            )
        }

        let periodStart = nextPeriodStart(for: wheel)
        let plan = RotationEngine.computeAssignments(memberIDs: memberIDs, choreIDs: choreIDs, history: history)

        var created: [Assignment] = []
        for entry in plan {
            guard let chore = chores.first(where: { $0.id.uuidString == entry.choreID }),
                  let member = members.first(where: { $0.id.uuidString == entry.memberID }) else { continue }
            let assignment = Assignment(periodStartDate: periodStart, chore: chore, member: member, wheel: wheel)
            container.mainContext.insert(assignment)
            created.append(assignment)
        }
        try? container.mainContext.save()
        objectWillChange.send()
        return created
    }

    /// Every period for a wheel, most recent first, each with its assignments sorted by chore
    /// name for a stable read.
    func periods(for wheel: Wheel) -> [(date: Date, assignments: [Assignment])] {
        let grouped = Dictionary(grouping: wheel.assignments, by: { $0.periodStartDate })
        return grouped.keys.sorted(by: >).map { date in
            let sorted = (grouped[date] ?? []).sorted { ($0.chore?.name ?? "") < ($1.chore?.name ?? "") }
            return (date: date, assignments: sorted)
        }
    }

    func toggleCompleted(_ assignment: Assignment) {
        assignment.completedAt = assignment.completedAt == nil ? .now : nil
        try? container.mainContext.save()
        objectWillChange.send()
    }

    /// Current streak for a member: consecutive most-recent periods where every one of their
    /// assigned chores was checked off, via the pure `RotationEngine.streak`.
    func streak(for member: Member) -> Int {
        guard let wheel = member.wheel else { return 0 }
        let history = wheel.assignments
            .filter { $0.member?.id == member.id }
            .map { assignment in
                AssignmentRecord(
                    memberID: member.id.uuidString,
                    choreID: assignment.chore?.id.uuidString ?? "",
                    periodStartDate: assignment.periodStartDate,
                    completedAt: assignment.completedAt
                )
            }
        return RotationEngine.streak(for: member.id.uuidString, history: history)
    }

    // MARK: Data

    func deleteAllData() {
        try? container.mainContext.delete(model: Assignment.self)
        try? container.mainContext.delete(model: Member.self)
        try? container.mainContext.delete(model: Chore.self)
        try? container.mainContext.delete(model: Wheel.self)
        try? container.mainContext.save()
        selectedWheelIDString = nil
        objectWillChange.send()
    }
}
