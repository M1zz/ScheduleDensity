//
//  PlanBlock+Return.swift
//  아이폰 · 맥이 함께 쓴다.
//

import Foundation

extension PlanBlock {
    /// 이 블록을 할 일로 되돌려도 잃는 것이 없는가.
    ///
    /// 되돌리기는 블록을 지우는 일이다. 돌아갈 할 일이 목록에 남아 있고, 블록에 따로 적은 것
    /// (성공 기준 · 메모 · 회고 · 잰 시간)이 없을 때만 된다. 캘린더에서 온 것은 캘린더가 주인이다.
    func canReturn(to todos: [BacklogItem]) -> Bool {
        let written = [successCriteria, deliverable, nextAction, reviewNote]
            .contains { !($0 ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        guard !written, calendarEventID == nil, reviewStatusRaw == nil, actualMinutes == nil else { return false }
        // 단계를 올린 블록은 "할 일 · 단계" 꼴이다. 앞머리가 할 일의 이름이다.
        let root = title.components(separatedBy: " · ").first ?? title
        return todos.contains { !$0.isCompleted && ($0.title == title || $0.title == root) }
    }
}

extension PlanBlock {
    /// 아이폰에서 다른 시각으로 옮겨도 되는가.
    ///
    /// 캘린더에서 온 것은 캘린더가 주인이라 다음 가져오기가 시각을 되돌린다. 종일은 시계 위에 서지 않는다.
    /// 적어 둔 것이 있어도 옮기기는 된다 — 되돌리기와 달리 잃는 것이 없다.
    var canMove: Bool { calendarEventID == nil && !isAllDay }
}
