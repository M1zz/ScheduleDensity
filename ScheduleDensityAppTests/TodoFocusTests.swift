import XCTest
@testable import ScheduleDensityApp

/// 별표 하나로 갈리는 목록 — 저장 자리를 나눠 쓰는 번개 · 단계 순서를 지우지 않고, 급한지는 마감이 말한다.
final class TodoFocusTests: XCTestCase {
    private let now = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 23, hour: 15))!

    private func item(_ title: String, important: Bool = false, hours: Double = 0.5, daysOld: Int = 5) -> BacklogItem {
        let item = BacklogItem(title: title, durationHours: hours, sortIndex: 0, categoryID: nil, weekStartDate: now)
        item.createdAt = now.addingTimeInterval(Double(-daysOld) * 86_400)
        item.isImportant = important
        return item
    }

    private func day(_ offset: Int) -> Date {
        Calendar.current.date(byAdding: .day, value: offset, to: Calendar.current.startOfDay(for: now))!
    }

    // MARK: 저장

    func testStarAloneLeavesNothingBehind() {
        let todo = item("a")
        XCTAssertFalse(todo.isImportant)
        todo.isImportant = true
        XCTAssertTrue(todo.isImportant)
        todo.isImportant = true
        XCTAssertEqual(todo.labelRaw, "!")
        todo.isImportant = false
        XCTAssertNil(todo.labelRaw)
    }

    func testStarAndBoltKeepEachOther() {
        let todo = item("a", important: true)
        todo.setFragmentAnswer(true, for: .start)
        todo.setFragmentAnswer(true, for: .closing)
        XCTAssertTrue(todo.isMarkedNow)
        XCTAssertTrue(todo.isImportant)
        todo.isImportant = false
        XCTAssertEqual(todo.labelRaw, "pick:yy")
        todo.isImportant = true
        todo.setFragmentAnswer(nil, for: .start)
        todo.setFragmentAnswer(nil, for: .closing)
        XCTAssertFalse(todo.isMarkedNow)
        XCTAssertTrue(todo.isImportant)
    }

    func testStarAndStepOrderKeepEachOther() {
        let todo = item("a", important: true)
        todo.stepOrder = .free
        XCTAssertEqual(todo.stepOrder, .free)
        XCTAssertTrue(todo.isImportant)
        todo.stepOrder = .sequential
        XCTAssertTrue(todo.isImportant)
        XCTAssertEqual(todo.stepOrder, .sequential)
    }

    // MARK: 가르기

    /// 별표가 없으면 쓰던 목록이 그대로다. 접히는 줄도 없다.
    func testWithoutStarsNothingMoves() {
        let items = [item("a"), item("b"), item("c")]
        let focus = TodoTree(items).focus(items, now: now) { _ in nil }
        XCTAssertEqual(focus.rest.map(\.title), ["a", "b", "c"])
        XCTAssertTrue(focus.now.isEmpty && focus.important.isEmpty && focus.folded.isEmpty)
    }

    func testFourKinds() {
        let bolt = item("번개")
        bolt.setFragmentAnswer(true, for: .start)
        bolt.setFragmentAnswer(true, for: .closing)
        let items = [item("중요", important: true), item("중요 급함", important: true), item("더 급함", important: true),
                     item("급함"), item("나머지"), bolt, item("오늘 적음", daysOld: 0)]
        let deadlines = ["중요": day(10), "중요 급함": day(2), "더 급함": day(-1), "급함": day(0)]
        let focus = TodoTree(items).focus(items, now: now) { deadlines[$0.title] }
        XCTAssertEqual(focus.now.map(\.title), ["더 급함", "중요 급함"])
        XCTAssertEqual(focus.important.map(\.title), ["중요"])
        XCTAssertEqual(focus.rest.map(\.title), ["급함", "번개", "오늘 적음"])
        XCTAssertEqual(focus.folded.map(\.title), ["나머지"])
    }

    func testUrgentMeansThroughTheDayAfterTomorrow() {
        XCTAssertFalse(TodoFocus.isUrgent(nil, now: now))
        XCTAssertTrue(TodoFocus.isUrgent(day(2), now: now))
        XCTAssertFalse(TodoFocus.isUrgent(day(3), now: now))
    }

    func testNudgesOneThing() {
        let big = item("큰 일", important: true, hours: 3), small = item("작은 일", important: true)
        let tree = TodoTree([big, small])
        XCTAssertEqual(tree.nudge(for: big, hasDay: false), .split)
        XCTAssertEqual(tree.nudge(for: small, hasDay: false), .pickDay)
        XCTAssertNil(tree.nudge(for: small, hasDay: true))
    }
}
