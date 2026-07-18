import Foundation

/// A minimal, Foundation-only snapshot of one past assignment — enough for the fairness
/// algorithm to reason about who had which chore and when. `AppModel` maps its SwiftData
/// `Assignment` objects to these before calling into the engine; the engine itself never
/// imports SwiftData or SwiftUI.
struct AssignmentRecord {
    let memberID: String
    let choreID: String
    let periodStartDate: Date
    let completedAt: Date?

    init(memberID: String, choreID: String, periodStartDate: Date, completedAt: Date? = nil) {
        self.memberID = memberID
        self.choreID = choreID
        self.periodStartDate = periodStartDate
        self.completedAt = completedAt
    }
}

/// One entry of a freshly computed rotation: this chore goes to this member.
struct RotationResult: Equatable {
    let choreID: String
    let memberID: String
}

/// Pure, deterministic fairness logic. No SwiftUI, no SwiftData — every function takes plain
/// values and returns plain values, so it can be unit-tested without a model container.
enum RotationEngine {

    /// Computes a fair assignment of every chore to a member for a brand-new period.
    ///
    /// For each chore (processed in `choreIDs` order), every member is ranked by:
    /// 1. **Recency** — the member whose most recent assignment (any chore) is oldest, or who
    ///    has never been assigned anything, ranks first.
    /// 2. **Total count** — ties in recency are broken by fewest total assignments ever.
    /// 3. **Input order** — remaining ties fall back to `memberIDs`' order, so a completely
    ///    fresh wheel assigns deterministically rather than arbitrarily.
    ///
    /// If the top-ranked member is the same one who most recently did THIS chore, the engine
    /// skips to the next-ranked member instead — unless that member is the only one available,
    /// in which case the repeat is unavoidable and allowed.
    ///
    /// After each chore is decided, the chosen member's recency and count are bumped forward
    /// immediately (within this same call only) so that a wheel with more chores than members
    /// still spreads the extra chores round-robin across the group instead of piling them all
    /// on one person or leaving chores unassigned.
    static func computeAssignments(
        memberIDs: [String],
        choreIDs: [String],
        history: [AssignmentRecord]
    ) -> [RotationResult] {
        guard !memberIDs.isEmpty, !choreIDs.isEmpty else { return [] }

        var lastAssignedRank: [String: Double] = [:]
        var totalCount: [String: Int] = [:]
        var lastMemberForChore: [String: String] = [:]
        var lastDateForChore: [String: Date] = [:]

        for record in history {
            totalCount[record.memberID, default: 0] += 1

            let epoch = record.periodStartDate.timeIntervalSince1970
            if let existing = lastAssignedRank[record.memberID] {
                lastAssignedRank[record.memberID] = max(existing, epoch)
            } else {
                lastAssignedRank[record.memberID] = epoch
            }

            if let existingDate = lastDateForChore[record.choreID] {
                if record.periodStartDate > existingDate {
                    lastDateForChore[record.choreID] = record.periodStartDate
                    lastMemberForChore[record.choreID] = record.memberID
                }
            } else {
                lastDateForChore[record.choreID] = record.periodStartDate
                lastMemberForChore[record.choreID] = record.memberID
            }
        }

        // A rank guaranteed to sit above every plausible real-world date, so a member touched
        // earlier in THIS pass still loses priority to anyone with an older (or no) history —
        // while still competing, in pass order, against other members touched this same pass
        // once real history stops mattering.
        let passBase = Date.distantFuture.timeIntervalSince1970
        var passStep = 0.0

        var results: [RotationResult] = []
        results.reserveCapacity(choreIDs.count)

        for choreID in choreIDs {
            func rank(_ id: String) -> (Double, Int, Int) {
                let recency = lastAssignedRank[id] ?? -Double.greatestFiniteMagnitude
                let count = totalCount[id] ?? 0
                let orderIndex = memberIDs.firstIndex(of: id) ?? Int.max
                return (recency, count, orderIndex)
            }

            let sorted = memberIDs.sorted { a, b in
                let ra = rank(a), rb = rank(b)
                if ra.0 != rb.0 { return ra.0 < rb.0 }
                if ra.1 != rb.1 { return ra.1 < rb.1 }
                return ra.2 < rb.2
            }

            guard var chosen = sorted.first else { continue }
            if chosen == lastMemberForChore[choreID], sorted.count > 1 {
                chosen = sorted[1]
            }

            results.append(RotationResult(choreID: choreID, memberID: chosen))

            totalCount[chosen, default: 0] += 1
            passStep += 1
            lastAssignedRank[chosen] = passBase + passStep
        }

        return results
    }

    /// The current streak for one member: consecutive periods, walking backward from the most
    /// recent period they had any chore in, where EVERY chore assigned to them that period was
    /// completed. Stops at the first period (going backward) that wasn't fully completed. A
    /// member with no assignment history has a streak of 0.
    static func streak(for memberID: String, history: [AssignmentRecord]) -> Int {
        let mine = history.filter { $0.memberID == memberID }
        guard !mine.isEmpty else { return 0 }

        let grouped = Dictionary(grouping: mine, by: { $0.periodStartDate })
        let periodsDescending = grouped.keys.sorted(by: >)

        var streak = 0
        for period in periodsDescending {
            let assignmentsThatPeriod = grouped[period] ?? []
            let allDone = assignmentsThatPeriod.allSatisfy { $0.completedAt != nil }
            if allDone {
                streak += 1
            } else {
                break
            }
        }
        return streak
    }
}
