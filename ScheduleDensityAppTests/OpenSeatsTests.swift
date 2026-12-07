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
