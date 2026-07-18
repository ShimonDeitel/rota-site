import XCTest
@testable import Rota

/// All expected values below were hand-verified against a plain-Python re-implementation of
/// the same ranking rules before being hardcoded here (see the fairness algorithm description
/// in RotationEngine.swift) — this is discrete/logical assignment, not a numeric formula, so
/// the check was a full simulation rather than a single equation.
final class RotaLogicTests: XCTestCase {

    private func day(_ n: Int) -> Date {
        var comps = DateComponents()
        comps.year = 2026; comps.month = 1; comps.day = 1
        let cal = Calendar(identifier: .gregorian)
        let base = cal.date(from: comps)!
        return cal.date(byAdding: .day, value: n, to: base)!
    }

    func testFreshWheelFirstAssignment() {
        // No history: every member ties on recency (never assigned) and count (0), so the
        // engine falls back to input order. First chore goes to the first member, and since
        // that member is now "used" for this pass, the second chore goes to the next.
        let result = RotationEngine.computeAssignments(
            memberIDs: ["A", "B", "C"],
            choreIDs: ["Dishes", "Trash"],
            history: []
        )
        XCTAssertEqual(result, [
            RotationResult(choreID: "Dishes", memberID: "A"),
            RotationResult(choreID: "Trash", memberID: "B")
        ])
    }

    func testFairnessOverMultiplePeriods() {
        // Single chore, three members, three periods. Each period the chore should go to
        // whoever has gone longest (or forever) without it — a full round-robin.
        var history: [AssignmentRecord] = []

        let period1 = RotationEngine.computeAssignments(memberIDs: ["A", "B", "C"], choreIDs: ["Dishes"], history: history)
        XCTAssertEqual(period1, [RotationResult(choreID: "Dishes", memberID: "A")])
        history.append(AssignmentRecord(memberID: "A", choreID: "Dishes", periodStartDate: day(1)))

        let period2 = RotationEngine.computeAssignments(memberIDs: ["A", "B", "C"], choreIDs: ["Dishes"], history: history)
        XCTAssertEqual(period2, [RotationResult(choreID: "Dishes", memberID: "B")])
        history.append(AssignmentRecord(memberID: "B", choreID: "Dishes", periodStartDate: day(2)))

        let period3 = RotationEngine.computeAssignments(memberIDs: ["A", "B", "C"], choreIDs: ["Dishes"], history: history)
        XCTAssertEqual(period3, [RotationResult(choreID: "Dishes", memberID: "C")])
    }

    func testRepeatAvoidanceWithAlternative() {
        // Two members, two chores. After period 1 (A: Dishes, B: Trash on the same date),
        // both members tie on recency and count for period 2, so input order alone would
        // repeat A on Dishes — the engine must swap to B instead since an alternative exists,
        // which in turn hands Trash to A (a fresh chore for A, not a repeat).
        var history: [AssignmentRecord] = []
        let period1 = RotationEngine.computeAssignments(memberIDs: ["A", "B"], choreIDs: ["Dishes", "Trash"], history: history)
        XCTAssertEqual(period1, [
            RotationResult(choreID: "Dishes", memberID: "A"),
            RotationResult(choreID: "Trash", memberID: "B")
        ])
        history.append(AssignmentRecord(memberID: "A", choreID: "Dishes", periodStartDate: day(1)))
        history.append(AssignmentRecord(memberID: "B", choreID: "Trash", periodStartDate: day(1)))

        let period2 = RotationEngine.computeAssignments(memberIDs: ["A", "B"], choreIDs: ["Dishes", "Trash"], history: history)
        XCTAssertEqual(period2, [
            RotationResult(choreID: "Dishes", memberID: "B"),
            RotationResult(choreID: "Trash", memberID: "A")
        ])
    }

    func testTieBreakByLowestTotalCount() {
        // A and B share the same most-recent-assignment date (day 1), so recency ties. A has
        // two total assignments (Dishes day0, Sweep day1) vs B's one (Dishes day1) — B must
        // win the untouched "Trash" chore on the count tiebreak.
        let history = [
            AssignmentRecord(memberID: "A", choreID: "Dishes", periodStartDate: day(0)),
            AssignmentRecord(memberID: "A", choreID: "Sweep", periodStartDate: day(1)),
            AssignmentRecord(memberID: "B", choreID: "Dishes", periodStartDate: day(1))
        ]
        let result = RotationEngine.computeAssignments(memberIDs: ["A", "B"], choreIDs: ["Trash"], history: history)
        XCTAssertEqual(result, [RotationResult(choreID: "Trash", memberID: "B")])
    }

    func testSingleMemberForcedRepeatWhenNoAlternative() {
        // Only one member exists, so both chores must go to them even though Dishes literally
        // repeats their last assignment — there is no alternative to swap to.
        let history = [AssignmentRecord(memberID: "A", choreID: "Dishes", periodStartDate: day(1))]
        let result = RotationEngine.computeAssignments(memberIDs: ["A"], choreIDs: ["Dishes", "Trash"], history: history)
        XCTAssertEqual(result, [
            RotationResult(choreID: "Dishes", memberID: "A"),
            RotationResult(choreID: "Trash", memberID: "A")
        ])
    }

    func testStreakBreaksAtFirstIncompletePeriodGoingBackward() {
        // Walking backward from day 3 (fully done) the streak stops at day 2 (incomplete),
        // never reaching day 1 (which was done) — streak is 1, not 2.
        let history = [
            AssignmentRecord(memberID: "A", choreID: "Dishes", periodStartDate: day(1), completedAt: day(1)),
            AssignmentRecord(memberID: "A", choreID: "Dishes", periodStartDate: day(2), completedAt: nil),
            AssignmentRecord(memberID: "A", choreID: "Trash", periodStartDate: day(3), completedAt: day(3)),
            AssignmentRecord(memberID: "A", choreID: "Dishes", periodStartDate: day(3), completedAt: day(3))
        ]
        XCTAssertEqual(RotationEngine.streak(for: "A", history: history), 1)
    }

    func testStreakCountsAllConsecutiveCompletedPeriods() {
        let history = (1...3).map {
            AssignmentRecord(memberID: "A", choreID: "Dishes", periodStartDate: day($0), completedAt: day($0))
        }
        XCTAssertEqual(RotationEngine.streak(for: "A", history: history), 3)
    }

    func testStreakIsZeroWithNoHistory() {
        XCTAssertEqual(RotationEngine.streak(for: "A", history: []), 0)
    }

    func testStreakIsZeroWhenMostRecentPeriodIncomplete() {
        let history = [
            AssignmentRecord(memberID: "A", choreID: "Dishes", periodStartDate: day(1), completedAt: day(1)),
            AssignmentRecord(memberID: "A", choreID: "Dishes", periodStartDate: day(2), completedAt: nil)
        ]
        XCTAssertEqual(RotationEngine.streak(for: "A", history: history), 0)
    }
}
