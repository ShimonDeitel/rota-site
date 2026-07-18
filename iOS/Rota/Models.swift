import Foundation
import SwiftData

/// How often a wheel re-spins. `days` feeds `RotationEngine`-adjacent scheduling in
/// `AppModel` (the next period's start date is the previous one plus this many days).
enum Period: String, CaseIterable, Identifiable, Codable {
    case daily
    case weekly

    var id: String { rawValue }
    var label: String { self == .daily ? "Daily" : "Weekly" }
    var days: Int { self == .daily ? 1 : 7 }
    /// Used on the Home screen's spin button ("Spin for Today" / "Spin for This Week").
    var spinButtonNoun: String { self == .daily ? "Today" : "This Week" }
}

/// A household's chore rotation: a set of members, a set of chores, and every period's
/// assignments. Deleting a wheel cascades to all three.
@Model
final class Wheel {
    var id: UUID
    var name: String
    var periodRaw: String
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \Member.wheel)
    var members: [Member] = []

    @Relationship(deleteRule: .cascade, inverse: \Chore.wheel)
    var chores: [Chore] = []

    @Relationship(deleteRule: .cascade, inverse: \Assignment.wheel)
    var assignments: [Assignment] = []

    var period: Period {
        get { Period(rawValue: periodRaw) ?? .weekly }
        set { periodRaw = newValue.rawValue }
    }

    init(name: String, period: Period = .weekly, createdAt: Date = .now) {
        self.id = UUID()
        self.name = name
        self.periodRaw = period.rawValue
        self.createdAt = createdAt
    }
}

/// A person on a wheel. `id` is a stable, app-owned UUID (independent of SwiftData's
/// `PersistentIdentifier`) so the Foundation-only `RotationEngine` can key off plain strings.
@Model
final class Member {
    var id: UUID
    var name: String
    /// Index into `RotaColor.wedgePalette` — stable per member, assigned at creation time.
    var colorTag: Int
    var createdAt: Date
    var wheel: Wheel?

    init(name: String, colorTag: Int, createdAt: Date = .now) {
        self.id = UUID()
        self.name = name
        self.colorTag = colorTag
        self.createdAt = createdAt
    }
}

/// A recurring task on a wheel.
@Model
final class Chore {
    var id: UUID
    var name: String
    var createdAt: Date
    var wheel: Wheel?

    init(name: String, createdAt: Date = .now) {
        self.id = UUID()
        self.name = name
        self.createdAt = createdAt
    }
}

/// One chore-to-member assignment for one period. `periodStartDate` identifies which period
/// this belongs to (all assignments created by the same spin share the same date).
/// `completedAt` is nil until the member checks it off in History.
@Model
final class Assignment {
    var periodStartDate: Date
    var completedAt: Date?
    var chore: Chore?
    var member: Member?
    var wheel: Wheel?

    init(periodStartDate: Date, chore: Chore?, member: Member?, wheel: Wheel?, completedAt: Date? = nil) {
        self.periodStartDate = periodStartDate
        self.chore = chore
        self.member = member
        self.wheel = wheel
        self.completedAt = completedAt
    }
}
