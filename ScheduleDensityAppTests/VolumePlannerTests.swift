//
//  VolumePlannerTests.swift
//  ScheduleDensityAppTests
//
//  새 할 일의 볼륨 제안 (→ Shared/VolumePlanner.swift).
//

import XCTest
@testable import ScheduleDensityApp

final class VolumePlannerTests: XCTestCase {
    private let cal = Calendar.current
    /// 어느 날 아침 9시.
    private var morning: Date {
        cal.date(bySettingHour: 9, minute: 0, second: 0,
                 of: Date(timeIntervalSince1970: 1_772_600_000))!
    }
    private var today: Date { cal.startOfDay(for: morning) }
    private func day(_ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: today)! }

    func testSmallVolumeIsOneDayToday() {
        let plan = VolumePlanner.plan(volume: 1, now: morning, calendar: cal) { _ in 0 }
        XCTAssertEqual(plan?.days, [day(0)])
        XCTAssertEqual(plan?.hoursPerDay, 1)
    }

    func testSixHoursSpreadsTwoHoursOverThreeDays() {
        let plan = VolumePlanner.plan(volume: 6, now: morning, calendar: cal) { _ in 0 }
        XCTAssertEqual(plan?.days, [day(0), day(1), day(2)])
        XCTAssertEqual(plan?.hoursPerDay, 2)
    }

    func testOddVolumeRoundsShareUpToQuarterHour() {
        // 5시간 → 사흘, 하루 1시간 40분 → 1시간 45분
        let plan = VolumePlanner.plan(volume: 5, now: morning, calendar: cal) { _ in 0 }
        XCTAssertEqual(plan?.days.count, 3)
        XCTAssertEqual(plan?.hoursPerDay, 1.75)
    }

    func testSkipsFullDaysAndKeepsDaysTogether() {
        // 내일이 꽉 찼다 — 이틀 연속으로 되는 가장 이른 자리는 모레부터.
        let busy: [Date: Double] = [day(1): 8]
        let plan = VolumePlanner.plan(volume: 4, now: morning, calendar: cal) { busy[$0] ?? 0 }
        XCTAssertEqual(plan?.days, [day(2), day(3)])
    }

    func testLateInTheDayStartsTomorrow() {
        let evening = cal.date(bySettingHour: 21, minute: 0, second: 0, of: morning)!
        let plan = VolumePlanner.plan(volume: 2, now: evening, calendar: cal) { _ in 0 }
        XCTAssertEqual(plan?.days, [day(1)])
    }

    func testFallsBackToFreestDaysWhenNothingFits() {
        // 어느 날도 2시간이 안 남는다 — 가장 덜 찬 날을 고른다 (넘친다는 것은 그림이 말한다).
        let plan = VolumePlanner.plan(volume: 2, now: morning, calendar: cal) { $0 == self.day(5) ? 6.5 : 7.5 }
        XCTAssertEqual(plan?.days, [day(5)])
    }

    func testZeroVolumeHasNoPlan() {
        XCTAssertNil(VolumePlanner.plan(volume: 0, now: morning, calendar: cal) { _ in 0 })
        XCTAssertFalse(VolumePlanner.suggests(volume: 0.5))
        XCTAssertTrue(VolumePlanner.suggests(volume: 1))
    }

    func testDoingRuleMarksOnlyPlannedDays() {
        let plan = VolumePlan(days: [day(0), day(2)], hoursPerDay: 2)
        let rule = plan.doingRule(calendar: cal)
        XCTAssertNil(rule.weekdays)
        XCTAssertEqual(rule.pattern?.count, 35)
        XCTAssertEqual(rule.pattern?.indices.filter { rule.pattern![$0] }, [0, 2])
    }
}
