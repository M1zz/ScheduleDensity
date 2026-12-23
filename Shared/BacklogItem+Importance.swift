//
//  BacklogItem+Importance.swift
//
//  **'중요' 하나만 사람이 말한다.** 급한지는 마감이 이미 말하므로 따로 묻지 않는다.
//  그 둘로 목록의 순서가 저절로 갈린다 (아이젠하워 매트릭스, 네 칸 표는 그리지 않는다):
//
//    중요 + 급함       → 지금 할 일 (맨 위)
//    중요 + 안 급함    → 중요한 일 (날을 정하거나 쪼개라고 권한다)
//    안 중요 + 급함    → 원래 자리
//    안 중요 + 안 급함 → 아래에 접어 둔다
//
//  별표가 하나도 없으면 목록은 예전 그대로다.
//
//  저장 자리는 `labelRaw`의 **끝에 붙는 `!` 하나**다 (`!` · `pick:yy!` · `order:free!`).
//  새 필드를 더하면 CloudKit 스키마를 Production 에 배포할 때까지 동기화가 멈춘다 — 번개와
//  단계 순서를 이 자리에 둔 것과 같은 이유다. 그 둘은 `plainLabel`로 읽고 써서 별표를 안 지운다.
//
//  ⚠️ 별표를 모르는 옛 버전은 `pick:yy!`를 '답 없음'으로 읽는다. 중요하지 않은 줄에는 아무 표식도
//     안 붙이므로 옛 버전에서 달라지는 것은 별표를 붙인 줄뿐이다.
//

import Foundation

extension BacklogItem {
    private static let importantMark = "!"

    /// 사람이 별표를 붙인 일인가. 최상위 할 일에만 뜻이 있다.
    var isImportant: Bool {
        get { labelRaw?.hasSuffix(Self.importantMark) == true }
        set {
            let plain = plainLabel
            labelRaw = newValue ? (plain ?? "") + Self.importantMark : plain
        }
    }

    /// 별표를 뗀 `labelRaw`. 번개(`pick:`)와 단계 순서(`order:`)는 이것만 읽고 쓴다.
    var plainLabel: String? {
        get {
            guard isImportant, let raw = labelRaw else { return labelRaw }
            let plain = String(raw.dropLast(Self.importantMark.count))
            return plain.isEmpty ? nil : plain
        }
        set { labelRaw = isImportant ? (newValue ?? "") + Self.importantMark : newValue }
    }
}

/// 별표와 마감으로 가른 목록. 두 앱이 같은 규칙으로 줄을 세운다.
struct TodoFocus {
    /// 중요하고 급하다.
    var now: [BacklogItem] = []
    /// 중요하지만 아직 안 급하다.
    var important: [BacklogItem] = []
    /// 원래 자리에 두는 것.
    var rest: [BacklogItem] = []
    /// 안 중요하고 안 급하다. 접어 둔다.
    var folded: [BacklogItem] = []

    /// 중요한 일 줄에 하나만 권한다. 큰 일은 쪼개기, 날이 없으면 날 정하기.
    enum Nudge { case split, pickDay }

    /// 마감이 지났거나 오늘 · 내일 · 모레인가.
    static func isUrgent(_ deadline: Date?, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard let deadline,
              let limit = calendar.date(byAdding: .day, value: 3, to: calendar.startOfDay(for: now)) else { return false }
        return deadline < limit
    }
}

extension TodoTree {
    /// 최상위 할 일들을 가른다. 칸 안의 순서는 받은 그대로 두고, 중요한 두 칸만 마감이 가까운 것부터 세운다.
    ///
    /// 번개를 붙인 일과 오늘 적은 일은 접지 않는다 — 앞의 것은 사람이 '바로 한다'고 말한 것이고,
    /// 뒤의 것은 적자마자 사라지면 안 적힌 줄 안다.
    func focus(_ items: [BacklogItem], now: Date = Date(), calendar: Calendar = .current,
               deadline: (BacklogItem) -> Date?) -> TodoFocus {
        var result = TodoFocus()
        guard items.contains(where: \.isImportant) else {
            result.rest = items
            return result
        }
        for item in items {
            let urgent = TodoFocus.isUrgent(deadline(item), now: now, calendar: calendar)
            if item.isImportant {
                if urgent { result.now.append(item) } else { result.important.append(item) }
            } else if urgent || markedStep(of: item) != nil
                        || calendar.isDate(item.createdAt, inSameDayAs: now) {
                result.rest.append(item)
            } else {
                result.folded.append(item)
            }
        }
        func soonest(_ list: [BacklogItem]) -> [BacklogItem] {
            list.enumerated().sorted {
                let (a, b) = (deadline($0.element) ?? .distantFuture, deadline($1.element) ?? .distantFuture)
                return a != b ? a < b : $0.offset < $1.offset
            }.map(\.element)
        }
        result.now = soonest(result.now)
        result.important = soonest(result.important)
        return result
    }

    /// 중요한 일에 권할 것 하나. 쪼갠 일은 첫 단계가 이미 서 있으니 날만 본다.
    func nudge(for item: BacklogItem, hasDay: Bool) -> TodoFocus.Nudge? {
        if !hasChildren(item), item.durationHours >= TodoSplitAdvisor.tooBigHours { return .split }
        return hasDay ? nil : .pickDay
    }
}
