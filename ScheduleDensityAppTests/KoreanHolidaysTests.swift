import XCTest
@testable import ScheduleDensityApp

/// 공휴일 셈 — 발표된 달력과 맞는가.
final class KoreanHolidaysTests: XCTestCase {
    private let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return c
    }()

    private func days(_ year: Int) -> [String] {
        KoreanHolidays.days(in: year, calendar: calendar).keys.sorted().map {
            "\(calendar.component(.month, from: $0))/\(calendar.component(.day, from: $0))"
        }
    }

    /// 2027년 월력요항: 대체공휴일 7일을 더해 24일.
    func testMatchesThePublished2027Calendar() {
        XCTAssertEqual(days(2027), ["1/1", "2/6", "2/7", "2/8", "2/9", "3/1", "5/1", "5/3", "5/5", "5/13", "6/6",
                                    "7/17", "7/19", "8/15", "8/16", "9/14", "9/15", "9/16", "10/3", "10/4",
                                    "10/9", "10/11", "12/25", "12/27"])
    }

    /// 추석과 개천절이 겹치면 연휴 뒤로 하루만 더 쉰다.
    func testOverlappingHolidaysGiveOneSubstitute() {
        XCTAssertEqual(days(2028).filter { $0.hasPrefix("10/") }, ["10/2", "10/3", "10/4", "10/5", "10/9"])
    }

    func testOnlyInKorea() {
        let christmas = calendar.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 15))!
        XCTAssertNotNil(KoreanHolidays.name(on: christmas, calendar: calendar, region: .southKorea))
        XCTAssertNil(KoreanHolidays.name(on: christmas, calendar: calendar, region: .unitedStates))
    }

    /// 음력 표가 시스템의 한국 음력과 같은가.
    func testLunarTableMatchesTheSystem() throws {
        guard #available(iOS 26, *) else { throw XCTSkip("한국 음력이 없는 시스템") }
        var dangi = Calendar(identifier: .dangi)
        dangi.timeZone = calendar.timeZone
        for year in 2026...2036 {
            for (day, name) in KoreanHolidays.days(in: year, calendar: calendar) where name == String(localized: "부처님오신날") {
                let c = dangi.dateComponents([.month, .day], from: day)
                XCTAssertEqual([c.month, c.day], [4, 8], "\(year)")
            }
            let names = KoreanHolidays.days(in: year, calendar: calendar)
            for (month, day) in [(1, 1), (8, 15)] {
                let hit = names.keys.contains {
                    let c = dangi.dateComponents([.month, .day], from: $0)
                    return c.month == month && c.day == day
                }
                XCTAssertTrue(hit, "\(year) 음력 \(month)/\(day)")
            }
        }
    }
}
