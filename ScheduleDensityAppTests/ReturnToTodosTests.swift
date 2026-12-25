import SwiftData
import XCTest
@testable import ScheduleDensityApp

/// 타임라인에 놓은 것 되돌리기 — 짚은 블록 하나만 지우고, 적은 것이 있으면 지우지 않는다.
@MainActor
final class ReturnToTodosTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        container = try ModelContainer(for: WeekBlocksStore.schema,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
    }

    private func block(_ title: String, at hour: Double = 9) -> PlanBlock {
        let b = PlanBlock(day: .wed, timeBand: .containing(hour), durationHours: 1, title: title,
                          successCriteria: "", deliverable: "", weekStartDate: .currentWeekStart, startHour: hour)
        context.insert(b)
        return b
    }

    private func todo(_ title: String, done: Bool = false) {
        let t = BacklogItem(title: title, durationHours: 1, sortIndex: 0, categoryID: nil, weekStartDate: .currentWeekStart)
        t.isCompleted = done
        context.insert(t)
    }

    private func hours() throws -> [Double] {
        try context.fetch(FetchDescriptor<PlanBlock>()).map(\.startHour).sorted()
    }

    func testRemovesOnlyTheChosenBlockAndKeepsTheTodo() throws {
        todo("기획서")
        let first = block("기획서", at: 9)
        _ = block("기획서", at: 14)
        try context.save()
        XCTAssertTrue(WeekBlocksStore.returnToTodos(first.persistentModelID, in: context))
        XCTAssertEqual(try hours(), [14], "제목이 같아도 짚은 것만 내려간다")
        XCTAssertEqual(try context.fetch(FetchDescriptor<BacklogItem>()).map(\.title), ["기획서"])
    }

    func testStepBlockReturnsToItsTodo() throws {
        todo("발표")
        let step = block("발표 · 초안")
        try context.save()
        XCTAssertTrue(WeekBlocksStore.returnToTodos(step.persistentModelID, in: context))
    }

    func testKeepsBlocksThatWouldLoseSomething() throws {
        todo("기획서")
        todo("끝낸 일", done: true)
        let noted = block("기획서"); noted.successCriteria = "초안 한 장"
        let reviewed = block("기획서"); reviewed.reviewStatusRaw = "done"
        let measured = block("기획서"); measured.actualMinutes = 20
        let imported = block("기획서"); imported.calendarEventID = "x"
        let orphan = block("맥에서만 세운 계획")
        let finished = block("끝낸 일")
        try context.save()
        for b in [noted, reviewed, measured, imported, orphan, finished] {
            XCTAssertFalse(WeekBlocksStore.returnToTodos(b.persistentModelID, in: context))
        }
        XCTAssertEqual(try hours().count, 6)
    }
}

/// 타임라인에 놓은 것 옮기기 — 짚은 블록의 시각만 바뀌고, 옮기기 전 자리로 그대로 돌아온다.
@MainActor
final class MoveBlockTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        container = try ModelContainer(for: WeekBlocksStore.schema,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
    }

    private func block(_ title: String, at hour: Double, hours: Double = 1) -> PlanBlock {
        let b = PlanBlock(day: .wed, timeBand: .containing(max(0, hour)), durationHours: hours, title: title,
                          successCriteria: "", deliverable: "", weekStartDate: .currentWeekStart, startHour: hour)
        context.insert(b)
        return b
    }

    func testMovesOnlyTheChosenBlockAndItsTimeBandFollows() throws {
        let first = block("기획서", at: 9)
        let other = block("기획서", at: 10)
        first.successCriteria = "초안 한 장"   // 적어 둔 것이 있어도 옮기기는 된다
        try context.save()

        let from = WeekBlocksStore.moveBlock(first.persistentModelID, to: 14.5, in: context)
        XCTAssertEqual(from?.startHour, 9)
        XCTAssertEqual(first.startHour, 14.5)
        XCTAssertEqual(first.timeBand, .afternoon, "시각을 옮기면 시간대도 따라온다")
        XCTAssertEqual(first.successCriteria, "초안 한 장")
        XCTAssertEqual(other.startHour, 10, "제목이 같아도 짚은 것만 옮긴다")
    }

    func testStaysInsideTheDay() throws {
        let long = block("긴 일", at: 9, hours: 2)
        try context.save()
        XCTAssertNotNil(WeekBlocksStore.moveBlock(long.persistentModelID, to: 23.5, in: context))
        XCTAssertEqual(long.startHour, 22, "하루 끝을 넘지 않게 앞으로 당긴다")
        XCTAssertNotNil(WeekBlocksStore.moveBlock(long.persistentModelID, to: -3, in: context))
        XCTAssertEqual(long.startHour, 0)
    }

    func testUndoRestoresABlockThatHadNoClockTime() throws {
        // 시각 없이 '저녁'으로만 서 있던 블록 — 되돌리면 다시 시각 없는 저녁이어야 한다.
        let loose = block("산책", at: -1)
        loose.timeBand = .evening
        try context.save()

        let from = try XCTUnwrap(WeekBlocksStore.moveBlock(loose.persistentModelID, to: 8, in: context))
        XCTAssertEqual(loose.timeBand, .morning)
        XCTAssertNotNil(WeekBlocksStore.setPlace(loose.persistentModelID, from, in: context))
        XCTAssertEqual(loose.startHour, -1)
        XCTAssertEqual(loose.timeBand, .evening)
    }

    func testLeavesCalendarAndAllDayBlocksAlone() throws {
        let imported = block("회의", at: 9); imported.calendarEventID = "x"
        let allDay = block("휴가", at: PlanBlock.allDayHour)
        try context.save()
        XCTAssertNil(WeekBlocksStore.moveBlock(imported.persistentModelID, to: 14, in: context))
        XCTAssertNil(WeekBlocksStore.moveBlock(allDay.persistentModelID, to: 14, in: context))
        XCTAssertEqual(imported.startHour, 9)
        XCTAssertEqual(allDay.startHour, PlanBlock.allDayHour)
    }
}
