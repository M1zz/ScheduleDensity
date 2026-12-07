//
//  SeatBoard.swift
//  ScheduleDensityApp
//
//  새 디자인 "무지개는 빈자리에 뜬다"의 셈.
//  오늘부터 7일, 날마다 자리 일곱. 빈자리에만 무지개색이 뜨고 찬 자리는 회색이다.
//  같은 일은 세로로 이어진 기둥이고, 기둥 안에서 '하는 날'과 '걸려 있는 날'이 갈린다.
//  걸려 있는 날도 자리를 차지한다 (끝나지 않은 일은 손대지 않는 날에도 나를 붙잡는다).
//
//  ⚠️ 화면과 떨어진 순수한 셈이다. 가장 한가한 날 고르기와 넘침 판정은 시험이 지킨다
//     (→ ScheduleDensityAppTests/OpenSeatsTests.swift).
//

import Foundation

/// 자리 하나의 상태.
enum SeatState: Equatable {
    case empty
    /// 하는 날. 값은 그 일의 `Event.laneKey`.
    case doing(String)
    /// 걸려 있는 날 (기간 안이지만 손대지 않는 날).
    case held(String)

    var key: String? {
        switch self {
        case .empty: return nil
        case .doing(let key), .held(let key): return key
        }
    }
}

/// 넘침 판정. 화면 세 곳(무지개 줄 · 입력 화면 · 날에 놓기)이 이 한 벌을 쓴다.
enum SeatLoad {
    /// 하루의 자리 수. 무지개 일곱 색과 같다.
    static let seatCount = 7

    enum Reason: Equatable {
        /// 붙잡는 일이 일곱을 넘었다.
        case seats
        /// 빈 시간이 남지 않았다 (점유율 100% 이상).
        case hours
    }

    /// 이 날이 넘쳤는가. 넘치지 않았으면 nil.
    /// 자리가 꼭 일곱인 날은 넘친 것이 아니다. 여덟째가 들어올 때 넘친다.
    static func overload(claims: Int, totalHours: Double, capacityHours: Double) -> Reason? {
        if claims > seatCount { return .seats }
        if capacityHours > 0, totalHours >= capacityHours { return .hours }
        return nil
    }
}

/// 하루 한 줄.
struct SeatDay: Identifiable, Equatable {
    let date: Date
    /// 자리 일곱 (왼쪽이 빨강).
    var seats: [SeatState]
    /// 일곱 자리에 못 앉은 일의 수.
    var overflow: Int
    /// 그날 실제로 쓰는 시간 (하는 날인 일들의 합).
    var totalHours: Double
    /// 잘 시간을 뺀 하루.
    var capacityHours: Double

    var id: Date { date }
    /// 그날 나를 붙잡는 일의 수 (하는 날 + 걸려 있는 날).
    var claims: Int { seats.reduce(0) { $0 + ($1 == .empty ? 0 : 1) } + overflow }
    var openSeats: Int { max(0, SeatLoad.seatCount - claims) }
    var slackHours: Double { max(0, capacityHours - totalHours) }
    var overload: SeatLoad.Reason? {
        SeatLoad.overload(claims: claims, totalHours: totalHours, capacityHours: capacityHours)
    }
}

/// 한 일이 한 세로줄에서 이어진 토막.
struct SeatPillar: Identifiable, Equatable {
    let key: String
    let column: Int
    let firstRow: Int
    /// 위에서 아래로, true = 하는 날, false = 걸려 있는 날.
    let doing: [Bool]
    var id: String { "\(key)#\(column)#\(firstRow)" }
}

/// 같은 세로줄에서 빈 날이 이어진 구간. 그 사이를 가는 줄로 잇는다.
struct SeatOpenRun: Identifiable, Equatable {
    let column: Int
    let firstRow: Int
    let lastRow: Int
    var id: String { "\(column)#\(firstRow)" }
}

/// 한 일이 자리를 달라고 하는 것. 일정(`Event`)에서 뽑아 건넨다.
struct SeatClaim {
    let key: String
    /// 배정된 세로줄 (0 = 빨강). 일곱을 넘을 수 있다.
    let lane: Int
    let hoursPerDay: Double
    let doesOn: (Date) -> Bool
    let holdsOn: (Date) -> Bool
}

struct SeatBoard: Equatable {
    var days: [SeatDay]

    static let empty = SeatBoard(days: [])

    /// 일정들을 7일 자리표에 앉힌다.
    ///
    /// 세로줄은 배정된 레인을 따른다. 같은 날 같은 자리를 둘이 달라고 하면
    /// 하는 날인 쪽이 앉고, 밀린 쪽은 오른쪽 첫 빈자리로 간다. 그마저 없으면 넘친 것으로 센다.
    static func make(dates: [Date], claims: [SeatClaim], capacityHours: Double) -> SeatBoard {
        let count = SeatLoad.seatCount
        let days = dates.map { date -> SeatDay in
            var seats = [SeatState](repeating: .empty, count: count)
            var waiting: [SeatState] = []
            var hours = 0.0
            // 하는 날을 먼저 앉힌다. 같은 순서면 왼쪽 레인부터.
            let today = claims
                .compactMap { claim -> (SeatClaim, Bool)? in
                    if claim.doesOn(date) { return (claim, true) }
                    if claim.holdsOn(date) { return (claim, false) }
                    return nil
                }
                .sorted { a, b in
                    if a.1 != b.1 { return a.1 }
                    return a.0.lane < b.0.lane
                }
            for (claim, doing) in today {
                if doing { hours += claim.hoursPerDay }
                let state: SeatState = doing ? .doing(claim.key) : .held(claim.key)
                if claim.lane >= 0, claim.lane < count, seats[claim.lane] == .empty {
                    seats[claim.lane] = state
                } else {
                    waiting.append(state)
                }
            }
            var overflow = 0
            for state in waiting {
                if let free = seats.firstIndex(of: .empty) { seats[free] = state } else { overflow += 1 }
            }
            return SeatDay(date: date, seats: seats, overflow: overflow,
                           totalHours: hours, capacityHours: capacityHours)
        }
        return SeatBoard(days: days)
    }

    /// 가장 한가한 날 = 붙잡는 일이 가장 적은 날. 같으면 빈 시간이 많은 날, 그것도 같으면 이른 날.
    var freestDay: SeatDay? { Self.freest(days) }

    static func freest(_ days: [SeatDay]) -> SeatDay? {
        days.min { a, b in
            if a.claims != b.claims { return a.claims < b.claims }
            if a.slackHours != b.slackHours { return a.slackHours > b.slackHours }
            return a.date < b.date
        }
    }

    /// 세로로 이어진 기둥들.
    var pillars: [SeatPillar] {
        var result: [SeatPillar] = []
        for column in 0..<SeatLoad.seatCount {
            var row = 0
            while row < days.count {
                guard let key = days[row].seats[column].key else { row += 1; continue }
                var doing: [Bool] = []
                var end = row
                while end < days.count, days[end].seats[column].key == key {
                    if case .doing = days[end].seats[column] { doing.append(true) } else { doing.append(false) }
                    end += 1
                }
                result.append(SeatPillar(key: key, column: column, firstRow: row, doing: doing))
                row = end
            }
        }
        return result
    }

    /// 이틀 넘게 이어진 빈 구간들.
    var openRuns: [SeatOpenRun] {
        var result: [SeatOpenRun] = []
        for column in 0..<SeatLoad.seatCount {
            var row = 0
            while row < days.count {
                guard days[row].seats[column] == .empty else { row += 1; continue }
                var end = row
                while end + 1 < days.count, days[end + 1].seats[column] == .empty { end += 1 }
                if end > row { result.append(SeatOpenRun(column: column, firstRow: row, lastRow: end)) }
                row = end + 1
            }
        }
        return result
    }
}

// MARK: - 일정에서 자리표로

extension ScheduleViewModel {
    /// 오늘부터 `count`일의 자리표. 레인 배정을 새로 돌린다 (`assignLanesToEvents`).
    /// 돌려주는 사전은 자리의 열쇠(`laneKey`)로 그 일정을 찾는 데 쓴다.
    func seatBoard(from start: Date = Date(), count: Int = 7) -> (board: SeatBoard, events: [String: Event]) {
        let calendar = Calendar.current
        let first = calendar.startOfDay(for: start)
        let dates = (0..<count).compactMap { calendar.date(byAdding: .day, value: $0, to: first) }
        guard let last = dates.last else { return (.empty, [:]) }

        let events = assignLanesToEvents().filter { $0.startDate <= last && $0.effectiveEndDate() >= first }
        let fill = fillSpanToEndDate
        var byKey: [String: Event] = [:]
        let claims = events.map { event -> SeatClaim in
            byKey[event.laneKey] = event
            return SeatClaim(key: event.laneKey,
                             lane: eventLaneAssignments[event.laneKey] ?? SeatLoad.seatCount,
                             hoursPerDay: event.hoursPerDay,
                             doesOn: { event.occursOn(date: $0) },
                             holdsOn: { fill && event.spansOn(date: $0) })
        }
        let board = SeatBoard.make(dates: dates, claims: claims,
                                   capacityHours: max(1.0, 24.0 - sleepHoursPerDay))
        return (board, byKey)
    }
}
