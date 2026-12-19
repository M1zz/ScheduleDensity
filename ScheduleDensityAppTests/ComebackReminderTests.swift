import XCTest
@testable import ScheduleDensityApp

/// 일요일 저녁 다음 주 미리 보기 — 다가오는 일요일에 울리고, 그다음 7일의 일정을 센다.
final class ComebackReminderTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return c
    }()

    func testNextFireIsTheComingSunday() {
        // 2026-12-18 은 금요일.
        let friday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 18, hour: 9))!
        XCTAssertEqual(ComebackReminder.nextFire(after: friday, minutes: 20 * 60, calendar: calendar),
                       calendar.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 20)))
    }

    func testPreviewCountsTheFollowingSevenDays() {
        let sunday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 20, hour: 20))!
        let wednesday = calendar.date(from: DateComponents(year: 2026, month: 12, day: 23))!
        let cal = calendar
        let everyDay: (Date) -> Bool = { _ in true }
        let onlyWednesday: (Date) -> Bool = { cal.isDate($0, inSameDayAs: wednesday) }
        let never: (Date) -> Bool = { _ in false }
        let week = ComebackReminder.preview(after: sunday,
                                            events: [(everyDay, 1), (onlyWednesday, 3), (never, 5)],
                                            calendar: calendar)
        XCTAssertEqual(week.count, 2)
        XCTAssertEqual(week.hours, 10)
        XCTAssertEqual(week.busiest?.hours, 4)
        XCTAssertTrue(calendar.isDate(week.busiest!.day, inSameDayAs: wednesday))
        XCTAssertNil(ComebackReminder.preview(after: sunday, events: [], calendar: calendar).busiest)
    }
}
