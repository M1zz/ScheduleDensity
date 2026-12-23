import SwiftData
import XCTest
@testable import ScheduleDensityApp

/// 일정 시작 알림 — 정한 분만큼 먼저, 지난 것은 빼고, 가까운 것부터 울린다.
final class EventStartReminderTests: XCTestCase {
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return c
    }()

    private func at(_ day: Int, _ hour: Int, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
    }

    func testStartDateReadsDayAndFractionalHour() {
        // 2026-12-21 은 월요일. 수요일(2) 9.5시 = 23일 9시 30분.
        XCTAssertEqual(EventStartReminder.startDate(weekStart: at(21, 0), day: 2, hour: 9.5, calendar: calendar),
                       at(23, 9, 30))
    }

    func testFiresBeforeStartInOrderAndSkipsPast() {
        let plans = [
            EventStartReminder.Plan(title: "내일", start: at(24, 9)),
            .init(title: "오늘", start: at(23, 14)),
            .init(title: "울릴 때가 지남", start: at(23, 12, 10)),
        ]
        let result = EventStartReminder.upcoming(plans, minutes: 15, now: at(23, 12))
        XCTAssertEqual(result.map(\.plan.title), ["오늘", "내일"])
        XCTAssertEqual(result.map(\.fire), [at(23, 13, 45), at(24, 8, 45)])
    }

    func testStaysUnderTheSystemLimitKeepingTheSoonest() {
        let plans = (0..<100).reversed().map {
            EventStartReminder.Plan(title: "\($0)", start: at(24, 0).addingTimeInterval(Double($0) * 3600))
        }
        let result = EventStartReminder.upcoming(plans, minutes: 5, now: at(23, 12))
        XCTAssertEqual(result.count, EventStartReminder.limit)
        XCTAssertEqual(result.first?.plan.title, "0")
    }

    /// 시각을 정한 계획만 울린다. 회사 안에 넣은 것도 들고, 종일 · 시각 미정 · 돌아본 것은 빠진다.
    @MainActor
    func testOnlyTimedUnreviewedPlansAreRead() throws {
        let container = try ModelContainer(for: PlanBlock.self,
                                           configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
        let context = ModelContext(container)
        func add(_ title: String, hour: Double, within: Bool = false, reviewed: Bool = false) {
            let block = PlanBlock(day: .wed, timeBand: .morning, durationHours: 1, title: title, successCriteria: "",
                                  deliverable: "", weekStartDate: .currentWeekStart, withinRoutine: within, startHour: hour)
            if reviewed { block.reviewStatusRaw = "done" }
            context.insert(block)
        }
        add("시각 있음", hour: 9.5)
        add("회사 안", hour: 14, within: true)
        add("시각 미정", hour: -1)
        add("종일", hour: PlanBlock.allDayHour)
        add("돌아봄", hour: 10, reviewed: true)
        try context.save()

        let plans = WeekBlocksStore.timedPlans(in: context).sorted { $0.start < $1.start }
        XCTAssertEqual(plans.map(\.title), ["시각 있음", "회사 안"])
        let start = Calendar.current.dateComponents([.hour, .minute], from: try XCTUnwrap(plans.first).start)
        XCTAssertEqual([start.hour, start.minute], [9, 30])
    }
}
