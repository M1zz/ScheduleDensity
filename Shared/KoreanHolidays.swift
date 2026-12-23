//
//  KoreanHolidays.swift
//  아이폰 · 맥이 함께 쓴다.
//
//  **쉬는 날인가, 무슨 날인가.** 캘린더 권한 없이 규칙으로 센다 (「관공서의 공휴일에 관한 규정」).
//
//  - 노동절 · 제헌절은 2026년부터 든다.
//  - 대체공휴일: 설날 · 추석은 일요일과 겹칠 때, 신정 · 현충일은 없음, 나머지는 토 · 일과 겹칠 때.
//    다른 공휴일과 겹쳐도 하루를 준다.
//  - 음력은 표로 둔다. 시스템의 중국 음력은 한국과 하루 어긋나는 해가 있다 (2027 · 2028년 설날).
//  - 선거일 · 임시공휴일은 그때그때 정해지는 것이라 들지 않는다.
//

import Foundation

enum KoreanHolidays {
    /// 그날의 공휴일 이름. 기기 지역이 대한민국일 때만 있다.
    static func name(on date: Date, calendar: Calendar = .current, region: Locale.Region? = Locale.current.region) -> String? {
        guard region == .southKorea else { return nil }
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let day = gregorian.startOfDay(for: date)
        return days(in: gregorian.component(.year, from: day), calendar: gregorian)[day]
    }

    private enum Substitute { case none, sunday, weekend }

    /// 설날 · 부처님오신날 · 추석 (월, 일).
    private static let lunar: [Int: [(Int, Int)]] = [
        2026: [(2, 17), (5, 24), (9, 25)], 2027: [(2, 7), (5, 13), (9, 15)], 2028: [(1, 27), (5, 2), (10, 3)],
        2029: [(2, 13), (5, 20), (9, 22)], 2030: [(2, 3), (5, 9), (9, 12)], 2031: [(1, 23), (5, 28), (10, 1)],
        2032: [(2, 11), (5, 16), (9, 19)], 2033: [(1, 31), (5, 6), (9, 8)], 2034: [(2, 19), (5, 25), (9, 27)],
        2035: [(2, 8), (5, 15), (9, 16)], 2036: [(1, 28), (5, 3), (10, 4)],
    ]

    /// 한 해의 공휴일 (0시 → 이름).
    static func days(in year: Int, calendar: Calendar) -> [Date: String] {
        func date(_ month: Int, _ day: Int) -> Date {
            calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? .distantPast
        }
        func shift(_ date: Date, _ days: Int) -> Date {
            calendar.date(byAdding: .day, value: days, to: date) ?? date
        }
        var groups: [(name: String, days: [Date], substitute: Substitute)] = [
            (String(localized: "신정"), [date(1, 1)], .none),
            (String(localized: "삼일절"), [date(3, 1)], .weekend),
            (String(localized: "노동절"), [date(5, 1)], .weekend),
            (String(localized: "어린이날"), [date(5, 5)], .weekend),
            (String(localized: "현충일"), [date(6, 6)], .none),
            (String(localized: "제헌절"), [date(7, 17)], .weekend),
            (String(localized: "광복절"), [date(8, 15)], .weekend),
            (String(localized: "개천절"), [date(10, 3)], .weekend),
            (String(localized: "한글날"), [date(10, 9)], .weekend),
            (String(localized: "성탄절"), [date(12, 25)], .weekend),
        ]
        if let moon = lunar[year] {
            let seollal = date(moon[0].0, moon[0].1), buddha = date(moon[1].0, moon[1].1), chuseok = date(moon[2].0, moon[2].1)
            groups.append((String(localized: "설날"), (-1...1).map { shift(seollal, $0) }, .sunday))
            groups.append((String(localized: "부처님오신날"), [buddha], .weekend))
            groups.append((String(localized: "추석"), (-1...1).map { shift(chuseok, $0) }, .sunday))
        }
        groups.sort { $0.days[0] < $1.days[0] }

        let all = Set(groups.flatMap(\.days))
        var result: [Date: String] = [:]
        var substitutes: [Date] = []
        for group in groups {
            let onWeekend = group.days.contains {
                let weekday = calendar.component(.weekday, from: $0)
                return weekday == 1 || (weekday == 7 && group.substitute == .weekend)
            }
            let overlaps = group.days.contains { result[$0] != nil }
            for day in group.days where result[day] == nil { result[day] = group.name }
            guard group.substitute != .none, onWeekend || overlaps, let last = group.days.last else { continue }
            var next = shift(last, 1)
            while all.contains(next) || substitutes.contains(next) || [1, 7].contains(calendar.component(.weekday, from: next)) {
                next = shift(next, 1)
            }
            substitutes.append(next)
        }
        for day in substitutes { result[day] = String(localized: "대체공휴일") }
        return result
    }
}
