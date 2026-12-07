//
//  SeatAdvisor.swift
//  ScheduleDensityApp
//
//  새 일정을 적거나 덩어리를 어느 날에 놓을 때, 저장하기 전에 그 입력을 보고
//  ① 넘치는 날이 있으면 사실만 한 줄로 알리고 (막지 않는다)
//  ② 바꾸면 확실히 나아지는 것이 있을 때만 한두 가지를 권한다.
//
//  셈은 전부 기기 안에서 한다. 네트워크도 AI 도 부르지 않는다.
//  규칙은 일부러 적다. 틀린 제안은 제안이 없는 것보다 나쁘다.
//
//    넘침 기준 (→ SeatLoad.overload): 이 일정을 넣은 뒤 그날
//      - 붙잡는 일이 일곱을 넘거나
//      - 빈 시간이 남지 않는다 (하는 날의 시간 합이 잘 시간을 뺀 하루 이상)
//
//    제안 규칙 (넘치는 날이 있을 때만):
//      1. 시작을 1~7일 늦추면 넘치는 날이 하나도 없어질 때 → 가장 가까운 그날로 옮기기
//      2. 하루짜리 일정이 빈 시간을 넘길 때, 다음 날과 반씩 나누면 두 날 모두
//         빈 시간이 남고 자리도 있을 때 → 이틀로 나누기
//

import Foundation

/// 하루가 지금 얼마나 찼는가 (이 일정을 넣기 전).
struct DayLoad: Equatable {
    let date: Date
    /// 그날 나를 붙잡는 일의 수 (하는 날 + 걸려 있는 날).
    var claims: Int
    /// 그날 쓰는 시간.
    var hours: Double
    /// 잘 시간을 뺀 하루.
    let capacity: Double

    var slackHours: Double { max(0, capacity - hours) }
}

/// 아직 저장하지 않은 입력.
struct SeatDraft {
    var start: Date
    var end: Date
    var hoursPerDay: Double
    /// 그날 실제로 손대는가. 둘째 값은 시작일이다 (5주 패턴과 격주는 시작일에서 센다).
    var doesOn: (_ date: Date, _ start: Date) -> Bool
    /// 손대지 않는 날에도 기간 내내 자리를 차지하는가 (설정 '종료일까지 이어서 칠하기').
    var holdsSpan: Bool = true
    /// 하루를 이틀로 나눠도 되는 입력인가 (5주 패턴 · 격주 일정은 나누면 뜻이 달라진다).
    var canSplit: Bool = true
    /// '이 날짜만 제외'로 뺀 날. 하지도 걸려 있지도 않다. 기간을 옮겨도 그 날짜 그대로다.
    var skips: Set<Date> = []

    func shifted(byDays days: Int) -> SeatDraft {
        let calendar = Calendar.current
        var copy = self
        copy.start = calendar.date(byAdding: .day, value: days, to: start) ?? start
        copy.end = calendar.date(byAdding: .day, value: days, to: end) ?? end
        return copy
    }
}

enum SeatAdvisor {
    struct Warning: Equatable {
        let date: Date
        let reason: SeatLoad.Reason
    }

    enum Suggestion: Equatable {
        /// 시작(과 끝)을 며칠 늦춘다.
        case moveStart(to: Date, byDays: Int)
        /// 하루를 이틀로 나눈다. 끝나는 날과 하루에 쓰는 시간.
        case splitInTwo(end: Date, hoursEach: Double)
    }

    /// 며칠 뒤까지 옮길 날을 찾는가.
    static let searchDays = 7
    /// 기간이 아주 길어도 여기까지만 본다.
    static let horizonDays = 120

    private static func days(of draft: SeatDraft) -> [Date] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: draft.start)
        let end = calendar.startOfDay(for: draft.end)
        guard start <= end else { return [] }
        var result: [Date] = []
        var date = start
        while date <= end, result.count < horizonDays {
            result.append(date)
            guard let next = calendar.date(byAdding: .day, value: 1, to: date) else { break }
            date = next
        }
        return result
    }

    /// 이 입력을 넣으면 처음으로 넘치는 날. 없으면 nil.
    /// 모르는 날(짐을 못 읽은 날)은 넘친다고 말하지 않는다.
    static func warning(for draft: SeatDraft, loads: [Date: DayLoad]) -> Warning? {
        let start = Calendar.current.startOfDay(for: draft.start)
        for date in days(of: draft) {
            guard let load = loads[date], !draft.skips.contains(date) else { continue }
            let does = draft.doesOn(date, start)
            guard does || draft.holdsSpan else { continue }
            let reason = SeatLoad.overload(claims: load.claims + 1,
                                           totalHours: load.hours + (does ? draft.hoursPerDay : 0),
                                           capacityHours: load.capacity)
            // 이미 넘쳐 있던 날이라도, 이 일정이 시간을 더 쓰지 않으면 시간 넘침은 이 일정 탓이 아니다.
            if reason == .hours, !does { continue }
            if let reason { return Warning(date: date, reason: reason) }
        }
        return nil
    }

    /// 넘치는 날이 있을 때만, 확실히 나아지는 것만.
    static func suggestions(for draft: SeatDraft, loads: [Date: DayLoad]) -> [Suggestion] {
        guard let warning = warning(for: draft, loads: loads) else { return [] }
        var result: [Suggestion] = []

        // 1. 시작을 늦추면 넘치는 날이 없어지는가.
        for offset in 1...searchDays {
            let moved = draft.shifted(byDays: offset)
            let start = Calendar.current.startOfDay(for: moved.start)
            let movedDays = days(of: moved)
            // 옮긴 기간의 짐을 다 알 때만 말한다.
            guard movedDays.allSatisfy({ loads[$0] != nil }) else { break }
            // 옮겼더니 하는 날이 하나도 없으면 옮긴 것이 아니라 없앤 것이다.
            guard movedDays.contains(where: { !moved.skips.contains($0) && moved.doesOn($0, start) }) else { continue }
            if self.warning(for: moved, loads: loads) == nil {
                result.append(.moveStart(to: start, byDays: offset))
                break
            }
        }

        // 2. 하루짜리가 빈 시간을 넘기면 다음 날과 반씩.
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: draft.start)
        if warning.reason == .hours, draft.canSplit,
           day == calendar.startOfDay(for: draft.end),
           draft.hoursPerDay >= 1, draft.hoursPerDay == draft.hoursPerDay.rounded(),
           let next = calendar.date(byAdding: .day, value: 1, to: day),
           let first = loads[day], let second = loads[next] {
            let half = draft.hoursPerDay / 2
            let fits: (DayLoad) -> Bool = {
                SeatLoad.overload(claims: $0.claims + 1, totalHours: $0.hours + half, capacityHours: $0.capacity) == nil
            }
            if fits(first), fits(second) {
                result.append(.splitInTwo(end: next, hoursEach: half))
            }
        }
        return result
    }
}

// MARK: - 지금의 짐 읽기

extension ScheduleViewModel {
    /// `from`부터 `to`까지 날마다 지금 얼마나 찼는가. `excluded`(고치는 중인 일정)는 빼고 센다.
    func dayLoads(from: Date, to: Date, excluding excluded: Event? = nil) -> [Date: DayLoad] {
        let calendar = Calendar.current
        let first = calendar.startOfDay(for: from)
        let last = calendar.startOfDay(for: to)
        guard first <= last else { return [:] }
        let events = fetchEvents().filter { $0 !== excluded && $0.startDate <= last && $0.effectiveEndDate() >= first }
        let capacity = max(1.0, 24.0 - sleepHoursPerDay)
        var result: [Date: DayLoad] = [:]
        var date = first
        var guardCount = 0
        while date <= last, guardCount < SeatAdvisor.horizonDays + SeatAdvisor.searchDays + 2 {
            var claims = 0
            var hours = 0.0
            for event in events {
                if event.occursOn(date: date) {
                    claims += 1
                    hours += event.hoursPerDay
                } else if fillSpanToEndDate, event.spansOn(date: date) {
                    claims += 1
                }
            }
            result[date] = DayLoad(date: date, claims: claims, hours: hours, capacity: capacity)
            guard let next = calendar.date(byAdding: .day, value: 1, to: date) else { break }
            date = next
            guardCount += 1
        }
        return result
    }

    /// 이 입력에 대한 알림과 제안을 한 번에.
    func seatAdvice(for draft: SeatDraft, excluding excluded: Event? = nil)
        -> (warning: SeatAdvisor.Warning?, suggestions: [SeatAdvisor.Suggestion])
    {
        let calendar = Calendar.current
        guard draft.start <= draft.end,
              let reach = calendar.date(byAdding: .day, value: SeatAdvisor.searchDays + 1, to: draft.end),
              let cap = calendar.date(byAdding: .day, value: SeatAdvisor.horizonDays + SeatAdvisor.searchDays, to: draft.start)
        else { return (nil, []) }
        let loads = dayLoads(from: draft.start, to: min(reach, cap), excluding: excluded)
        let warning = SeatAdvisor.warning(for: draft, loads: loads)
        return (warning, warning == nil ? [] : SeatAdvisor.suggestions(for: draft, loads: loads))
    }
}
