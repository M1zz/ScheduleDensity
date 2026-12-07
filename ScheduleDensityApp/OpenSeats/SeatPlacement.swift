//
//  SeatPlacement.swift
//  ScheduleDensityApp
//
//  "이 일을 목요일에 놓는다"를 **이미 있는 칸만으로** 적는 셈.
//
//  새 칸을 더하지 않는다 (할 일 · 계획은 맥 앱과 같은 CloudKit 레코드를 쓴다).
//  놓은 날은 무지개 줄(Event)의 '하는 날'이다:
//    - 기간이 없던 할 일: 그날 하루짜리 줄을 긋는다 (시작 = 끝 = 그날).
//    - 마감이 있던 할 일: 기간(시작 ~ 마감)은 그대로 두고, 5주 패턴에서 그날만 '하는 날'로 켠다.
//      마감 하루만 켜 두던 기본 표시(→ TodoEventBridge.workDayRule)는 놓은 날로 바뀐다.
//  그래서 마감은 지켜지고, 놓은 날에 시간이 들어가 빈 시간이 줄고, 걸려 있는 날은 그대로 자리를 차지한다.
//
//  못 적는 경우는 놓기를 내놓지 않는다 (틀리게 적느니 안 적는다):
//    - 마감이 그날보다 앞이다
//    - 기간이 35일 이상이다 (5주 패턴이 한 바퀴 돌아 엉뚱한 날이 켜진다)
//    - 요일 · 회차로 하는 날을 정해 둔 줄이다 (하루만 더할 수 없다)
//

import Foundation

enum SeatPlacement {
    struct Plan: Equatable {
        let start: Date
        let end: Date
        /// 시작일에서 센 35일 패턴.
        let pattern: [Bool]
    }

    private static func offset(_ from: Date, _ to: Date) -> Int {
        Calendar.current.dateComponents([.day], from: from, to: to).day ?? 0
    }

    private static func pattern(start: Date, doing: [Date]) -> [Bool] {
        var pattern = [Bool](repeating: false, count: 35)
        for date in doing {
            let index = offset(start, date)
            if pattern.indices.contains(index) { pattern[index] = true }
        }
        return pattern
    }

    /// `day`에 놓으면 줄이 어떻게 되는가. 못 놓으면 nil.
    /// - Parameters:
    ///   - period: 지금 그어져 있는 기간. 없으면 nil.
    ///   - doing: 그 기간 안에서 지금 '하는 날'들.
    static func placing(on day: Date, period: (start: Date, end: Date)?, doing: [Date]) -> Plan? {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: day)
        guard let period else {
            return Plan(start: day, end: day, pattern: pattern(start: day, doing: [day]))
        }
        let end = calendar.startOfDay(for: period.end)
        let start = min(calendar.startOfDay(for: period.start), day)
        guard day <= end, offset(start, end) < 35 else { return nil }
        var days = Set(doing.map { calendar.startOfDay(for: $0) })
        // 마감 하루만 켜 둔 기본 표시는 놓은 날이 대신한다.
        if days == [end], start != end { days = [] }
        days.insert(day)
        return Plan(start: start, end: end, pattern: pattern(start: start, doing: Array(days)))
    }

    /// `day`에 놓은 것을 거둔다. 하는 날이 하나도 안 남으면 마감 하루를 다시 켠다.
    /// 하루짜리 줄(시작 = 끝)은 거두면 줄 자체가 없어져야 하므로 nil.
    static func takingBack(from day: Date, period: (start: Date, end: Date), doing: [Date]) -> Plan? {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: day)
        let start = calendar.startOfDay(for: period.start)
        let end = calendar.startOfDay(for: period.end)
        guard start != end, offset(start, end) < 35 else { return nil }
        var days = Set(doing.map { calendar.startOfDay(for: $0) })
        days.remove(day)
        if days.isEmpty { days = [end] }
        return Plan(start: start, end: end, pattern: pattern(start: start, doing: Array(days)))
    }

    /// 놓아 둔 날인가. 여러 날짜리 줄의 마감 하루는 기본 표시라 '놓은 날'로 세지 않는다. 다만 오늘이면 오늘 일이다.
    static func placedDays(period: (start: Date, end: Date), doing: [Date], today: Date) -> [Date] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: period.start)
        let end = calendar.startOfDay(for: period.end)
        let today = calendar.startOfDay(for: today)
        return doing.map { calendar.startOfDay(for: $0) }
            .filter { $0 >= today && ($0 != end || start == end || $0 == today) }
            .sorted()
    }
}
