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
