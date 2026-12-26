//
//  CoreLogicTests.swift
//  ScheduleDensityAppTests
//
//  이 앱의 핵심 계산 — 무지개 밀도와 할 일 단계 — 이 그대로 맞는지 지킨다.
//

import SwiftData
import XCTest
@testable import ScheduleDensityApp

final class DensityCalculatorTests: XCTestCase {

    private let cal = Calendar.current

    private func day(_ offset: Int, from base: Date = Calendar.current.startOfDay(for: Date())) -> Date {
        cal.date(byAdding: .day, value: offset, to: base)!
    }

    func testRangeHasOneEntryPerDayInclusive() {
        let result = DensityCalculator.calculateRangeDensity(from: day(0), to: day(6), events: [])
        XCTAssertEqual(result.count, 7)
        XCTAssertTrue(result.allSatisfy { $0.density == 0 })
    }

    func testEventCountsOnlyInsideItsPeriod() {
        let event = Event(title: "출장", startDate: day(1), endDate: day(3))
        let result = DensityCalculator.calculateRangeDensity(from: day(0), to: day(4), events: [event])
        XCTAssertEqual(result.map(\.density), [0, 1, 1, 1, 0])
    }

    func testOverlappingEventsStackUp() {
        let a = Event(title: "A", startDate: day(0), endDate: day(2), color: "#FF3B30")
        let b = Event(title: "B", startDate: day(2), endDate: day(4), color: "#007AFF")
        let result = DensityCalculator.calculateRangeDensity(from: day(0), to: day(4), events: [a, b])
        XCTAssertEqual(result.map(\.density), [1, 1, 2, 1, 1])
    }

    func testExcludedDateDoesNotCount() {
        let event = Event(title: "운동", startDate: day(0), endDate: day(2), excludedDates: [day(1)])
        let middle = DensityCalculator.calculateDensity(for: day(1), events: [event])
        XCTAssertEqual(middle.density, 0)
    }
}

final class TodoTreeTests: XCTestCase {

    func testAdvanceCompletesStepsInOrderThenTheTodo() {
        let todo = BacklogItem(title: "이사 준비")
        let first = TodoTree.makeStep(under: todo, title: "박스 사기", sortIndex: 0)
        let second = TodoTree.makeStep(under: todo, title: "짐 싸기", sortIndex: 1)
        let tree = TodoTree([todo, first, second])

        XCTAssertEqual(tree.currentStep(of: todo)?.title, "박스 사기")
        tree.advance(todo)
        XCTAssertTrue(first.isCompleted)
        XCTAssertFalse(todo.isCompleted, "단계가 남아 있으면 할 일은 끝나지 않는다")
        XCTAssertEqual(tree.currentStep(of: todo)?.title, "짐 싸기")

        tree.advance(todo)
        XCTAssertTrue(todo.isCompleted, "마지막 단계를 끝내면 할 일도 끝난다")
        XCTAssertEqual(tree.doneLeafCount(of: todo), tree.leafCount(of: todo))
    }

    func testRewindUndoesOnlyTheLastStep() {
        let todo = BacklogItem(title: "보고서")
        let first = TodoTree.makeStep(under: todo, title: "자료", sortIndex: 0)
        let second = TodoTree.makeStep(under: todo, title: "쓰기", sortIndex: 1)
        let tree = TodoTree([todo, first, second])
        tree.advance(todo)
        tree.advance(todo)

        tree.rewind(todo)
        XCTAssertTrue(first.isCompleted)
        XCTAssertFalse(second.isCompleted)
        XCTAssertFalse(todo.isCompleted)
    }
}

/// 타이머가 세는 것 — 켠 시각이 아니라 일정에 적힌 시각까지, 겹치면 가장 짧은 일을 센다.
final class ScheduleClockTests: XCTestCase {

    private let midnight = Calendar.current.startOfDay(for: Date())

    private func at(_ hour: Double) -> Date { midnight.addingTimeInterval(hour * 3600) }

    private func slot(_ title: String, _ start: Double, _ end: Double) -> ScheduleSlot {
        ScheduleSlot(id: "\(title)-\(start)", title: title, iconName: "timer", colorHex: nil,
                     start: at(start), end: at(end), isFlexible: false)
    }

    func testCountsDownToTheEndWrittenInTheSchedule() throws {
        let now = try XCTUnwrap(ScheduleClock.current([slot("기획서", 9, 11)], at: at(9.5)))
        XCTAssertEqual(now.remaining(at: at(9.5)), 1.5 * 3600, accuracy: 0.001)
        XCTAssertEqual(now.progress(at: at(9.5)), 0.25, accuracy: 0.001)
    }

    func testShortestOfOverlappingSlotsIsTheCurrentOne() {
        let slots = [slot("회사", 9, 18), slot("식사", 13, 14)]
        XCTAssertEqual(ScheduleClock.current(slots, at: at(13.5))?.title, "식사")
        XCTAssertEqual(ScheduleClock.overlapping(slots, at: at(13.5)).map(\.title), ["식사", "회사"])
        XCTAssertEqual(ScheduleClock.current(slots, at: at(14))?.title, "회사", "끝난 순간부터는 세지 않는다")
    }

    func testSleepCutAtMidnightIsCountedAsOne() throws {
        // 하루 화면은 23–07시 잠을 자정에서 둘로 자른다. 23:30 에 "30분 남음"이면 틀린 답이다.
        let slots = ScheduleClock.merged([slot("수면", 24, 31), slot("수면", 23, 24)])
        XCTAssertEqual(slots.count, 1)
        let sleep = try XCTUnwrap(ScheduleClock.current(slots, at: at(23.5)))
        XCTAssertEqual(sleep.remaining(at: at(23.5)), 7.5 * 3600, accuracy: 0.001)
    }

    func testBetweenSlotsNothingIsCountedAndNextIsKnown() {
        let slots = [slot("운동", 20, 21), slot("기획서", 9, 10), slot("회의", 15, 16)]
        XCTAssertNil(ScheduleClock.current(slots, at: at(12)))
        XCTAssertEqual(ScheduleClock.next(slots, at: at(12))?.title, "회의")
    }
}

/// 적은 것은 앱을 껐다 켜도 그대로다 — 파일에 적고, 닫고, 같은 파일을 새로 열어 읽는다.
@MainActor
final class StoreReopenTests: XCTestCase {

    private var folder: URL!

    override func setUp() async throws {
        folder = URL.temporaryDirectory.appending(path: "StoreReopenTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    override func tearDown() async throws {
        try? FileManager.default.removeItem(at: folder)
    }

    /// 사람의 스토어가 아니라 시험 폴더의 파일을 연다. iCloud 는 쓰지 않는다.
    private func open(_ schema: Schema, _ name: String) throws -> ModelContainer {
        try ModelContainer(for: schema, configurations: ModelConfiguration(
            schema: schema, url: folder.appending(path: name), cloudKitDatabase: .none))
    }

    func testTodosStepsAndPlacedBlocksSurviveReopening() throws {
        try autoreleasepool {
            let context = ModelContext(try open(WeekBlocksStore.schema, "todos.store"))
            let todo = BacklogItem(title: "이사 준비")
            let first = TodoTree.makeStep(under: todo, title: "박스 사기", sortIndex: 0)
            let second = TodoTree.makeStep(under: todo, title: "짐 싸기", sortIndex: 1)
            first.isCompleted = true
            let block = PlanBlock(day: .wed, timeBand: .containing(9), durationHours: 1, title: "이사 준비",
                                  successCriteria: "", deliverable: "", weekStartDate: .currentWeekStart, startHour: 9)
            [todo, first, second].forEach(context.insert)
            context.insert(block)
            try context.save()
            XCTAssertNotNil(WeekBlocksStore.moveBlock(block.persistentModelID, to: 14.5, in: context))
        }

        let context = ModelContext(try open(WeekBlocksStore.schema, "todos.store"))
        let items = try context.fetch(FetchDescriptor<BacklogItem>())
        let todo = try XCTUnwrap(items.first { $0.title == "이사 준비" })
        let tree = TodoTree(items)
        XCTAssertEqual(tree.leafCount(of: todo), 2, "단계가 제 할 일에 그대로 달려 있다")
        XCTAssertEqual(tree.doneLeafCount(of: todo), 1, "끝낸 단계는 끝난 채다")
        XCTAssertEqual(tree.currentStep(of: todo)?.title, "짐 싸기")
        XCTAssertEqual(try context.fetch(FetchDescriptor<PlanBlock>()).map(\.startHour), [14.5], "옮긴 시각이 남는다")
    }

    func testRainbowEventsSurviveReopening() throws {
        let schema = Schema([Event.self])
        let start = Calendar.current.startOfDay(for: Date())
        let end = Calendar.current.date(byAdding: .day, value: 2, to: start)!
        try autoreleasepool {
            let context = ModelContext(try open(schema, "events.store"))
            context.insert(Event(title: "출장", startDate: start, endDate: end))
            try context.save()
        }
        let events = try ModelContext(try open(schema, "events.store")).fetch(FetchDescriptor<Event>())
        XCTAssertEqual(events.map(\.title), ["출장"])
        XCTAssertEqual(DensityCalculator.calculateRangeDensity(from: start, to: end, events: events).map(\.density), [1, 1, 1])
    }
}
