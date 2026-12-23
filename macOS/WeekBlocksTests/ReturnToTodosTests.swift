import SwiftData
import XCTest
@testable import WeekBlocks

/// 시간표에 놓은 것 되돌리기 — 블록만 지우고 할 일은 그대로 하나, 잃을 것이 있으면 메뉴에 서지 않는다.
@MainActor
final class ReturnToTodosTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext { container.mainContext }

    override func setUp() async throws {
        container = try ModelContainer(for: PlanBlock.self, BacklogItem.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none))
    }

    private func block(_ title: String, at hour: Double = 9) -> PlanBlock {
        let b = PlanBlock(day: .wed, timeBand: .containing(hour), durationHours: 1, title: title,
                          successCriteria: "", deliverable: "", weekStartDate: Date().weekStart(), startHour: hour)
        context.insert(b)
        return b
    }

    private func todo(_ title: String) -> BacklogItem {
        let t = BacklogItem(title: title, durationHours: 1, sortIndex: 0, weekStartDate: Date().weekStart())
        context.insert(t)
        return t
    }

    func testReturningRemovesTheBlockAndKeepsOneTodo() throws {
        let items = [todo("발표")]
        let placed = block("발표 · 초안", at: 9)
        _ = block("발표 · 초안", at: 14)
        XCTAssertTrue(placed.canReturn(to: items))
        BacklogSection.returnToBacklog(placed, allItems: items, weekStart: Date().weekStart(), context: context)
        XCTAssertEqual(try context.fetch(FetchDescriptor<PlanBlock>()).map(\.startHour), [14])
        XCTAssertEqual(try context.fetch(FetchDescriptor<BacklogItem>()).map(\.title), ["발표"])
    }

    func testMenuStaysAwayWhenSomethingWouldBeLost() {
        let items = [todo("기획서")]
        XCTAssertTrue(block("기획서").canReturn(to: items))
        let noted = block("기획서"); noted.successCriteria = "초안 한 장"
        let measured = block("기획서"); measured.actualMinutes = 20
        let imported = block("기획서"); imported.calendarEventID = "x"
        for b in [noted, measured, imported, block("시간표에서 바로 세운 계획")] {
            XCTAssertFalse(b.canReturn(to: items))
        }
    }
}
