//
//  SeatDemo.swift
//  ScheduleDensityApp
//
//  새 디자인 스크린샷용 데모 데이터 (DEBUG 빌드에서만, 실행 인자로만 켜진다).
//    -seatDemo YES                 빈 스토어에 일정 · 할 일을 채운다
//    -seatDemoOpen <화면>          rainbow · event · plan · add · addFull · ask 중 하나를 연 채로 뜬다
//  출시 빌드에는 들어가지 않는다.
//

#if DEBUG
import Foundation
import SwiftData

enum SeatDemo {
    static var isOn: Bool { UserDefaults.standard.bool(forKey: "seatDemo") }
    static var open: String? { UserDefaults.standard.string(forKey: "seatDemoOpen") }
    static var startsOnRainbow: Bool { ["rainbow", "event", "plan", "add", "addFull"].contains(open ?? "") }

    @MainActor
    static func seed(events: ModelContext, todos: ModelContext) {
        guard isOn else { return }
        let cal = Calendar.current, today = cal.startOfDay(for: .now)
        func day(_ n: Int) -> Date { cal.date(byAdding: .day, value: n, to: today)! }
        func pattern(_ on: [Int]) -> [Bool] {
            var p = [Bool](repeating: false, count: 35)
            on.forEach { p[$0] = true }
            return p
        }

        var placedToken: String?
        if ((try? todos.fetchCount(FetchDescriptor<BacklogItem>())) ?? 0) == 0 {
            let report = BacklogItem(title: "3분기 보고서", durationHours: 0, sortIndex: 0)
            let shelf = BacklogItem(title: "주방 선반", durationHours: 0, sortIndex: 1)
            let trip = BacklogItem(title: "부산 여행 계획", durationHours: 1, sortIndex: 2)
            let moving = BacklogItem(title: "이사 짐 정리", durationHours: 6, sortIndex: 3)
            let receipt = BacklogItem(title: "영수증 사진 찍기", durationHours: 0.08, sortIndex: 4)
            let reply = BacklogItem(title: "다나에게 금요일 답장", durationHours: 0.08, sortIndex: 5)
            [report, shelf, trip, moving, receipt, reply].forEach(todos.insert)
            todos.insert(TodoTree.makeStep(under: report, title: "머리말 쓰기", sortIndex: 0, durationHours: 1.5))
            todos.insert(TodoTree.makeStep(under: report, title: "지역별 그래프 그리기", sortIndex: 1, durationHours: 1))
            todos.insert(TodoTree.makeStep(under: shelf, title: "자른 면 사포질", sortIndex: 0, durationHours: 1))
            try? todos.save()
            placedToken = shelf.dragToken
        }

        guard ((try? events.fetchCount(FetchDescriptor<Event>())) ?? 0) == 0 else { return }
        // (이름, 시작, 끝, 하는 날(시작에서 센 날), 하루 시간)
        let samples: [(String, Int, Int, [Int], Double)] = [
            ("제안서 마감", 0, 2, [0, 1], 4),
            ("동아리 공연 준비", 0, 5, [0, 1, 2, 4, 5], 3),
            ("치과", 0, 0, [0], 1),
            ("분기 정산", 0, 0, [0], 6),
            ("집들이 준비", 2, 4, [0, 1], 3),
            ("자격증 공부", 3, 6, [0, 1, 3], 2),
            ("가족 여행", 4, 5, [0, 1], 9),
            ("워크숍", 4, 4, [0], 3),
            ("세금 신고", 4, 6, [0, 2], 1),
            ("이사 견적", 4, 4, [0], 1),
            ("독서 모임", 4, 4, [0], 1),
            ("운동", 4, 6, [0, 2], 1),
        ]
        for (title, from, to, on, hours) in samples {
            events.insert(Event(title: title, startDate: day(from), endDate: day(to), color: UUID().uuidString,
                                hoursPerDay: hours, weeklyPattern: pattern(on)))
        }
        if let placedToken {
            // 오늘 놓아 둔 일: 할 일에 이어진 하루짜리 줄.
            let placed = Event(title: "주방 선반", startDate: today, endDate: today, color: UUID().uuidString,
                               hoursPerDay: 1, weeklyPattern: pattern([0]))
            placed.todoToken = placedToken
            events.insert(placed)
        }
        try? events.save()
    }
}
#endif
