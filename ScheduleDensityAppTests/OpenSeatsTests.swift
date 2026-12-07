//
//  OpenSeatsTests.swift
//  ScheduleDensityAppTests
//
//  새 디자인 "무지개는 빈자리에 뜬다"의 셈: 자리표, 가장 한가한 날, 넘침 판정.
//

import XCTest
@testable import ScheduleDensityApp

final class OpenSeatsTests: XCTestCase {
    private let cal = Calendar.current
    private var day0: Date { cal.startOfDay(for: Date(timeIntervalSince1970: 1_772_600_000)) }
    private func day(_ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: day0)! }
    private var week: [Date] { (0..<7).map(day) }

    /// `doing` 날에 하고, `from...to` 동안 걸려 있는 일.
    private func claim(_ key: String, lane: Int, hours: Double = 1, from: Int, to: Int, doing: Set<Int>) -> SeatClaim {
        let start = day(from), end = day(to)
        let doingDates = Set(doing.map(day))
        return SeatClaim(key: key, lane: lane, hoursPerDay: hours,
                         doesOn: { doingDates.contains($0) },
                         holdsOn: { $0 >= start && $0 <= end })
    }

    private func seatDay(_ n: Int, claims: Int, hours: Double, capacity: Double = 17) -> SeatDay {
        let seats = (0..<SeatLoad.seatCount).map { $0 < claims ? SeatState.doing("e\($0)") : .empty }
        return SeatDay(date: day(n), seats: seats, overflow: max(0, claims - SeatLoad.seatCount),
                       totalHours: hours, capacityHours: capacity)
    }

    // MARK: 자리표

    func testHeldDaysTakeASeatButNoHours() {
        let board = SeatBoard.make(dates: week,
                                   claims: [claim("a", lane: 0, hours: 3, from: 0, to: 2, doing: [0, 1])],
                                   capacityHours: 17)
        XCTAssertEqual(board.days[0].seats[0], .doing("a"))
        XCTAssertEqual(board.days[2].seats[0], .held("a"))
        XCTAssertEqual(board.days[2].claims, 1, "걸려 있는 날도 자리를 차지한다")
        XCTAssertEqual(board.days[2].totalHours, 0, "걸려 있는 날은 시간을 쓰지 않는다")
        XCTAssertEqual(board.days[1].slackHours, 14)
        XCTAssertEqual(board.days[3].claims, 0)
    }

    func testOnePillarPerRunAndOpenRuns() {
        let board = SeatBoard.make(dates: week,
                                   claims: [claim("a", lane: 0, from: 0, to: 2, doing: [0, 1]),
                                            claim("b", lane: 0, from: 4, to: 6, doing: [4, 6])],
                                   capacityHours: 17)
        let pillars = board.pillars
        XCTAssertEqual(pillars.count, 2)
        XCTAssertEqual(pillars[0].doing, [true, true, false])
        XCTAssertEqual(pillars[1].firstRow, 4)
        XCTAssertEqual(pillars[1].doing, [true, false, true])
        // 첫 세로줄은 하루만 비어 잇는 줄이 없고, 나머지 여섯 줄은 7일 내내 빈다.
        XCTAssertEqual(board.openRuns.count, 6)
        XCTAssertFalse(board.openRuns.contains { $0.column == 0 })
    }

    func testSameLaneCollisionMovesRightAndEighthOverflows() {
        var claims = [claim("a", lane: 0, from: 0, to: 0, doing: [0]),
                      claim("b", lane: 0, from: 0, to: 0, doing: [])]
        var board = SeatBoard.make(dates: week, claims: claims, capacityHours: 17)
        XCTAssertEqual(board.days[0].seats[0], .doing("a"), "하는 날인 쪽이 제 자리에 앉는다")
        XCTAssertEqual(board.days[0].seats[1], .held("b"))

        claims = (0..<8).map { claim("e\($0)", lane: $0, from: 0, to: 0, doing: [0]) }
        board = SeatBoard.make(dates: week, claims: claims, capacityHours: 17)
        XCTAssertEqual(board.days[0].overflow, 1)
        XCTAssertEqual(board.days[0].claims, 8)
        XCTAssertEqual(board.days[0].overload, .seats)
    }

    // MARK: 가장 한가한 날

    func testFreestDayHasFewestClaims() {
        // 빈 시간은 0번 날이 더 많지만, 붙잡는 일은 3번 날이 더 적다.
        let days = [seatDay(0, claims: 3, hours: 1), seatDay(3, claims: 2, hours: 12), seatDay(5, claims: 4, hours: 0)]
        XCTAssertEqual(SeatBoard.freest(days)?.date, day(3))
    }

    func testFreestDayTieGoesToMoreFreeTimeThenEarlier() {
        var days = [seatDay(0, claims: 2, hours: 9), seatDay(1, claims: 2, hours: 4), seatDay(2, claims: 2, hours: 6)]
        XCTAssertEqual(SeatBoard.freest(days)?.date, day(1), "같으면 빈 시간이 많은 날")
        days = [seatDay(4, claims: 2, hours: 4), seatDay(1, claims: 2, hours: 4)]
        XCTAssertEqual(SeatBoard.freest(days)?.date, day(1), "그것도 같으면 이른 날")
        XCTAssertNil(SeatBoard.freest([]))
    }

    // MARK: 넘침

    func testOverloadRule() {
        XCTAssertNil(SeatLoad.overload(claims: 7, totalHours: 10, capacityHours: 17), "꼭 일곱은 넘친 것이 아니다")
        XCTAssertEqual(SeatLoad.overload(claims: 8, totalHours: 10, capacityHours: 17), .seats)
        XCTAssertEqual(SeatLoad.overload(claims: 2, totalHours: 17, capacityHours: 17), .hours, "빈 시간이 0이면 넘친 것")
        XCTAssertEqual(SeatLoad.overload(claims: 2, totalHours: 20, capacityHours: 17), .hours)
        XCTAssertNil(SeatLoad.overload(claims: 2, totalHours: 16.5, capacityHours: 17))
    }
}

// MARK: - 넘침 알림과 제안 규칙

final class SeatAdvisorTests: XCTestCase {
    private let cal = Calendar.current
    private var day0: Date { cal.startOfDay(for: Date(timeIntervalSince1970: 1_772_600_000)) }
    private func day(_ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: day0)! }

    /// 0…20번 날의 짐. 적지 않은 날은 비어 있다.
    private func loads(_ busy: [Int: (claims: Int, hours: Double)], capacity: Double = 17) -> [Date: DayLoad] {
        var result: [Date: DayLoad] = [:]
        for n in 0...20 {
            let b = busy[n] ?? (0, 0)
            result[day(n)] = DayLoad(date: day(n), claims: b.claims, hours: b.hours, capacity: capacity)
        }
        return result
    }

    private func draft(_ from: Int, _ to: Int, hours: Double = 2, everyDay: Bool = true) -> SeatDraft {
        SeatDraft(start: day(from), end: day(to), hoursPerDay: hours, doesOn: { _, _ in everyDay })
    }

    func testNoWarningNoSuggestionWhenThereIsRoom() {
        let l = loads([0: (6, 10)])
        XCTAssertNil(SeatAdvisor.warning(for: draft(0, 0), loads: l), "일곱째 자리는 넘침이 아니다")
        XCTAssertTrue(SeatAdvisor.suggestions(for: draft(0, 0), loads: l).isEmpty, "알릴 것이 없으면 제안도 없다")
    }

    func testWarnsWhenEighthSeatOrNoFreeTime() {
        XCTAssertEqual(SeatAdvisor.warning(for: draft(0, 2), loads: loads([1: (7, 3)])),
                       .init(date: day(1), reason: .seats))
        XCTAssertEqual(SeatAdvisor.warning(for: draft(0, 2, hours: 3), loads: loads([2: (2, 14)])),
                       .init(date: day(2), reason: .hours), "14 + 3 = 17시간이면 빈 시간이 0")
        XCTAssertNil(SeatAdvisor.warning(for: draft(0, 2, hours: 2.5), loads: loads([2: (2, 14)])))
    }

    func testHeldDayDoesNotAddHours() {
        // 그날은 걸려만 있다 (손대지 않는다). 시간은 더하지 않으므로 시간 넘침을 말하지 않는다.
        let held = SeatDraft(start: day(0), end: day(2), hoursPerDay: 5, doesOn: { date, _ in date != self.day(1) })
        XCTAssertNil(SeatAdvisor.warning(for: held, loads: loads([1: (2, 17)])))
        // 하지만 자리는 차지한다.
        XCTAssertEqual(SeatAdvisor.warning(for: held, loads: loads([1: (7, 0)]))?.reason, .seats)
        // 기간을 칠하지 않는 설정이면 걸려 있는 날은 자리도 안 쓴다.
        var plain = held
        plain.holdsSpan = false
        XCTAssertNil(SeatAdvisor.warning(for: plain, loads: loads([1: (7, 0)])))
    }

    func testSuggestsNearestLaterStartThatClearsEveryDay() {
        // 0번 날이 꽉 찼고 1번 날도 꽉 찼다. 2번 날부터는 비어 있다.
        let l = loads([0: (7, 0), 1: (7, 0)])
        XCTAssertEqual(SeatAdvisor.suggestions(for: draft(0, 0), loads: l), [.moveStart(to: day(2), byDays: 2)])
    }

    func testNoMoveSuggestionWhenNothingWithinAWeekHelps() {
        var busy: [Int: (claims: Int, hours: Double)] = [:]
        for n in 0...10 { busy[n] = (7, 0) }
        XCTAssertTrue(SeatAdvisor.suggestions(for: draft(0, 0), loads: loads(busy)).isEmpty)
    }

    func testNoMoveSuggestionBeyondKnownDays() {
        // 옮긴 기간의 끝을 모르면 말하지 않는다.
        var l = loads([0: (7, 0)])
        l[day(3)] = nil
        XCTAssertTrue(SeatAdvisor.suggestions(for: draft(0, 2), loads: l).isEmpty)
    }

    func testSplitInTwoOnlyWhenBothDaysKeepFreeTime() {
        // 하루 6시간짜리인데 그날 12시간이 차 있다 (17시간 중). 다음 날은 비어 있다.
        var l = loads([0: (2, 12), 1: (1, 2)])
        let suggestions = SeatAdvisor.suggestions(for: draft(0, 0, hours: 6), loads: l)
        XCTAssertTrue(suggestions.contains(.splitInTwo(end: day(1), hoursEach: 3)))
        XCTAssertTrue(suggestions.contains(.moveStart(to: day(1), byDays: 1)))

        // 다음 날도 반을 못 받으면 나누자고 하지 않는다.
        l = loads([0: (2, 12), 1: (1, 15)])
        XCTAssertFalse(SeatAdvisor.suggestions(for: draft(0, 0, hours: 6), loads: l).contains { if case .splitInTwo = $0 { return true } else { return false } })

        // 반으로 나눠도 그날이 넘치면 하지 않는다.
        l = loads([0: (2, 16), 1: (0, 0)])
        XCTAssertFalse(SeatAdvisor.suggestions(for: draft(0, 0, hours: 6), loads: l).contains { if case .splitInTwo = $0 { return true } else { return false } })

        // 여러 날짜리 · 반 시간이 30분 단위로 안 떨어지는 것 · 나눌 수 없는 입력에는 하지 않는다.
        l = loads([0: (2, 12), 1: (1, 2)])
        XCTAssertFalse(SeatAdvisor.suggestions(for: draft(0, 1, hours: 6), loads: l).contains { if case .splitInTwo = $0 { return true } else { return false } })
        XCTAssertFalse(SeatAdvisor.suggestions(for: draft(0, 0, hours: 5.5), loads: l).contains { if case .splitInTwo = $0 { return true } else { return false } })
        var fixed = draft(0, 0, hours: 6)
        fixed.canSplit = false
        XCTAssertFalse(SeatAdvisor.suggestions(for: fixed, loads: l).contains { if case .splitInTwo = $0 { return true } else { return false } })
    }
}

// MARK: - 날에 놓기

final class SeatPlacementTests: XCTestCase {
    private let cal = Calendar.current
    private var day0: Date { cal.startOfDay(for: Date(timeIntervalSince1970: 1_772_600_000)) }
    private func day(_ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: day0)! }
    private func on(_ pattern: [Bool]) -> [Int] { pattern.indices.filter { pattern[$0] } }

    func testPlacingAnUndatedTodoDrawsOneDay() {
        let plan = SeatPlacement.placing(on: day(3), period: nil, doing: [])
        XCTAssertEqual(plan?.start, day(3))
        XCTAssertEqual(plan?.end, day(3))
        XCTAssertEqual(on(plan!.pattern), [0])
    }

    func testPlacingKeepsTheDeadlineAndReplacesTheDefaultMark() {
        // 0번 날부터 9번 날(마감)까지 걸려 있고, 기본 표시로 마감 하루만 하는 날이다.
        let plan = SeatPlacement.placing(on: day(4), period: (day(0), day(9)), doing: [day(9)])
        XCTAssertEqual(plan?.start, day(0))
        XCTAssertEqual(plan?.end, day(9), "마감은 그대로다")
        XCTAssertEqual(on(plan!.pattern), [4], "놓은 날이 하는 날이 된다")
        // 이미 놓은 날이 있으면 더한다.
        let more = SeatPlacement.placing(on: day(6), period: (day(0), day(9)), doing: [day(4)])
        XCTAssertEqual(on(more!.pattern), [4, 6])
    }

    func testPlacingBeforeTheStartPullsTheStartEarlier() {
        let plan = SeatPlacement.placing(on: day(1), period: (day(3), day(9)), doing: [day(9)])
        XCTAssertEqual(plan?.start, day(1))
        XCTAssertEqual(on(plan!.pattern), [0])
    }

    func testCannotPlaceAfterTheDeadlineOrOnALongSpan() {
        XCTAssertNil(SeatPlacement.placing(on: day(10), period: (day(0), day(9)), doing: [day(9)]))
        XCTAssertNil(SeatPlacement.placing(on: day(4), period: (day(0), day(40)), doing: []), "35일 이상은 5주 패턴으로 못 적는다")
    }

    func testTakingBackRestoresTheDefaultMark() {
        let plan = SeatPlacement.takingBack(from: day(4), period: (day(0), day(9)), doing: [day(4)])
        XCTAssertEqual(on(plan!.pattern), [9])
        XCTAssertNil(SeatPlacement.takingBack(from: day(4), period: (day(4), day(4)), doing: [day(4)]),
                     "하루짜리 줄은 거두면 줄이 없어진다")
    }

    func testPlacedDaysIgnoreTheDefaultDeadlineMarkUntilThatDay() {
        XCTAssertEqual(SeatPlacement.placedDays(period: (day(0), day(9)), doing: [day(9)], today: day(2)), [])
        XCTAssertEqual(SeatPlacement.placedDays(period: (day(0), day(9)), doing: [day(4)], today: day(2)), [day(4)])
        XCTAssertEqual(SeatPlacement.placedDays(period: (day(0), day(9)), doing: [day(9)], today: day(9)), [day(9)], "마감 날이 오면 오늘 일이다")
        XCTAssertEqual(SeatPlacement.placedDays(period: (day(4), day(4)), doing: [day(4)], today: day(2)), [day(4)])
    }
}
