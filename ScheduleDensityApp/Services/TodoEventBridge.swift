//
//  TodoEventBridge.swift
//  ScheduleDensityApp
//
//  할 일과 무지개를 잇는 다리.
//
//  할 일에 한 줄 적으면 그건 단발성 심부름처럼 보인다. 하지만 "언제까지"가 붙는 순간
//  그건 오늘부터 그 날까지 계속 나를 붙잡고 있는 일이 된다. 그 매여 있음을 눈으로 보려고
//  무지개가 있는 것이므로, 데드라인을 정하면 오늘부터 그 날까지 한 줄이 그어져야 한다.
//
//  반대 방향도 같다. 무지개에 줄 하나가 새로 생기면 그건 아직 덩어리진 채다.
//  할 일로 가져가 단계로 쪼개야 실제로 손을 댈 수 있다.
//
//  ⚠️ 두 스토어는 완전히 분리돼 있다 (일정=로컬 전용, 할 일=맥앱과 공유하는 CloudKit).
//     그래서 연결 고리는 일정 쪽에만 둔다 — Event.todoToken → BacklogItem.dragToken.
//     맥앱과 공유하는 할 일 스키마는 건드리지 않는다.
//

import Foundation
import SwiftData

extension Notification.Name {
    /// 할 일의 기간(무지개에 그은 줄)이 바뀌었다.
    ///
    /// 그 줄 하나가 바뀌면 '오늘인가 · 이번 주인가 · 밀렸나'가 통째로 다시 답해져야 하고
    /// (→ TodoWhen), 맥 계획도 거기 맞춰 따라가야 한다. 일정 스토어와 할 일 목록은
    /// 서로 다른 컨테이너라 @Query로는 서로를 못 보므로, 바꾼 쪽이 알린다.
    static let todoPeriodDidChange = Notification.Name("todoPeriodDidChange")
}

@MainActor
final class TodoEventBridge {
    static let shared = TodoEventBridge()

    /// 일정 쪽은 뷰모델을 거친다. CloudKit 증분 동기화·화면 갱신이 전부 여기 붙어 있어서,
    /// 컨텍스트에 직접 넣으면 무지개가 갱신되지 않는다.
    private weak var schedule: ScheduleViewModel?
    /// 할 일 쪽은 별도 컨테이너(맥앱과 공유하는 CloudKit 스토어).
    private(set) var todoContainer: ModelContainer?
    /// 일정 스토어. 읽기는 여기서 직접 한다 —
    /// 뷰모델의 fetchEvents는 맥에서 비춰 온 읽기 전용 미러까지 섞어 주기 때문.
    private(set) var eventContainer: ModelContainer?

    private init() {}

    func attach(schedule: ScheduleViewModel) {
        self.schedule = schedule
    }

    func attach(todoContainer: ModelContainer) {
        self.todoContainer = todoContainer
    }

    func attach(eventContainer: ModelContainer) {
        self.eventContainer = eventContainer
    }

    private var todoContext: ModelContext? { todoContainer?.mainContext }

    // MARK: - 할 일 → 무지개

    /// 오늘부터 데드라인까지 무지개에 한 줄을 긋는다. (시작일을 안 정했을 때)
    @discardableResult
    func drawRainbow(for item: BacklogItem, deadline: Date, hours: Double) -> Bool {
        drawRainbow(for: item, from: Date(), to: deadline, hours: hours)
    }

    /// 시작일부터 종료일까지 무지개에 한 줄을 긋는다.
    /// 이미 그어져 있으면 그 줄의 날짜만 고쳐서, 줄이 두 개로 늘어나지 않게 한다.
    @discardableResult
    func drawRainbow(for item: BacklogItem, from startDate: Date, to endDate: Date, hours: Double) -> Bool {
        guard let schedule else { return false }
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: startDate)
        let end = max(today, calendar.startOfDay(for: endDate))

        let workDays = workDayRule(from: today, to: end)

        if let existing = event(for: item) {
            existing.title = item.title
            existing.startDate = today
            existing.endDate = end
            existing.hoursPerDay = max(0.5, hours)
            existing.weeklyPattern = workDays.pattern
            existing.selectedWeekdays = workDays.weekdays
            schedule.updateEvent(existing)
            NotificationCenter.default.post(name: .todoPeriodDidChange, object: nil)
            return true
        }

        let event = Event(
            title: item.title,
            startDate: today,
            endDate: end,
            color: UUID().uuidString,   // 실제 색은 배정된 레인이 정한다.
            hoursPerDay: max(0.5, hours),
            // 오늘부터 마감까지 통째로 매여 있고(옅은 칸), 실제로 손대는 날은 아래 규칙대로.
            // 짐작일 뿐이므로 칸을 눌러 언제든 고칠 수 있다.
            selectedWeekdays: workDays.weekdays,
            weeklyPattern: workDays.pattern,
            importance: .medium
        )
        event.todoToken = item.dragToken
        schedule.addEvent(event)
        NotificationCenter.default.post(name: .todoPeriodDidChange, object: nil)
        return true
    }

    /// 볼륨 제안(→ VolumePlanner)을 받아들였다 — 제안한 날들만 하는 날로 한 줄을 긋는다.
    /// 첫날부터 마지막 날까지가 기간이고, 그 사이 안 하는 날은 걸려 있는 날(빗금)이다.
    @discardableResult
    func drawRainbow(for item: BacklogItem, plan: VolumePlan) -> Bool {
        guard drawRainbow(for: item, from: plan.start, to: plan.end, hours: plan.hoursPerDay),
              let event = event(for: item) else { return false }
        let rule = plan.doingRule()
        event.weeklyPattern = rule.pattern
        event.selectedWeekdays = rule.weekdays
        schedule?.updateEvent(event)
        NotificationCenter.default.post(name: .todoPeriodDidChange, object: nil)
        return true
    }

    /// 마감이 붙은 일에서 '실제로 시간 쓰는 날'을 어떻게 잡을지.
    ///
    /// 할 일에 붙는 마감은 대개 그 날 한 번에 끝내는 일이지, 매주 돌아오는 일이 아니다.
    /// 그런데 마감 요일로 반복을 걸면 기간 한가운데에 뜬금없이 진한 칸이 생겨서
    /// "이 날은 왜 진하지?"가 된다. 그래서 35일 주기 패턴에 **마감 하루만** 켜 둔다.
    ///
    /// 35일을 넘는 먼 마감은 그 패턴이 다시 돌아오므로, 그럴 때만 마감 요일 반복으로 둔다.
    /// (다섯 주 넘게 걸리는 일이라면 실제로도 여러 날 손을 대야 한다.)
    private func workDayRule(from start: Date, to end: Date) -> (pattern: [Bool]?, weekdays: [Int]?) {
        let calendar = Calendar.current
        let days = calendar.dateComponents([.day], from: start, to: end).day ?? 0
        guard days >= 0, days < 35 else {
            return (nil, [calendar.component(.weekday, from: end)])
        }
        var pattern = [Bool](repeating: false, count: 35)
        pattern[days] = true
        return (pattern, nil)
    }

    /// 이 할 일에 걸린 데드라인(= 이어진 줄의 종료일).
    func deadline(for item: BacklogItem) -> Date? {
        event(for: item)?.endDate
    }

    /// 이 할 일이 무지개에서 차지하고 있는 기간.
    func period(for item: BacklogItem) -> (start: Date, end: Date)? {
        guard let event = event(for: item) else { return nil }
        return (event.startDate, event.endDate)
    }

    /// 지금 그어져 있는 기간을 토큰별로 한 번에 읽는다. 목록에서 줄마다 훑지 않으려고.
    ///
    /// 목록이 '오늘인가 · 이번 주인가 · 언제까지인가'를 전부 이 한 벌로 판정한다
    /// (→ `TodoWhen`). 예전에는 끝나는 날만 읽어 갔는데, 그러면 "오늘부터 시작하는 일"과
    /// "다음 주에 시작해서 다음 주에 끝나는 일"이 화면에서 구분되지 않는다.
    func periodsByToken() -> [String: (start: Date, end: Date)] {
        var byToken: [String: [Event]] = [:]
        for event in storedEvents() {
            if let token = event.todoToken { byToken[token, default: []].append(event) }
        }
        // 같은 할 일에 줄이 여럿이면 event(for:)와 같은 하나를 고른다 — 목록과 상세가 다른 기한을 말하지 않게.
        return byToken.compactMapValues { events in
            pick(events).map { ($0.startDate, $0.endDate) }
        }
    }

    /// 무지개에는 그어져 있는데 아직 할 일로 안 가져온 일들 — 그중 이번 주에 걸친 것만.
    ///
    /// 다음 달에 끝나는 일까지 전부 이번 주 할 일에 세우면 목록이 일정표가 된다.
    /// 이번 주와 겹치는 것만이 지금 손을 대야 하는 일이다.
    func pendingFromRainbow(weekStart: Date) -> [Event] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: weekStart)
        guard let end = calendar.date(byAdding: .day, value: 6, to: start) else { return [] }
        return storedEvents()
            .filter { event in
                event.todoToken == nil
                    && calendar.startOfDay(for: event.startDate) <= end
                    && calendar.startOfDay(for: event.effectiveEndDate()) >= start
            }
            // 급한 것부터. 목록 맨 위를 차지하는 자리라 순서가 곧 우선순위로 읽힌다.
            .sorted { $0.effectiveEndDate() < $1.effectiveEndDate() }
    }

    /// 데드라인을 지우면 그어 둔 줄도 같이 지운다. 할 일을 지울 때도 이걸 쓴다.
    ///
    /// ⚠️ 여기서는 따로 묻지 않는다. 사람은 이미 할 일 쪽에서 지우겠다고 답했고,
    ///    그 답에 딸려 오는 줄이라 한 번 더 묻는 것은 잔소리다. 다만 **iCloud 에서도
    ///    지워지는 것은 같고**, 못 지웠으면 그 사실이 그대로 올라간다 —
    ///    조용히 삼키면 지운 줄 알았던 것이 무지개에 남는다
    ///    (→ ScheduleViewModel.deleteEvent, TodoDeletion.swift).
    ///
    /// 그을 줄이 애초에 없으면 성공이다. 지울 것이 없는 것과 못 지운 것은 다르다.
    @MainActor
    @discardableResult
    func clearRainbow(for item: BacklogItem) async -> Result<Void, Error> {
        guard let schedule, let event = event(for: item) else { return .success(()) }
        let result = await schedule.deleteEvent(event)
        if case .success = result {
            NotificationCenter.default.post(name: .todoPeriodDidChange, object: nil)
        }
        return result
    }

    /// 할 일 제목을 고치면 무지개에 그어 둔 줄의 이름도 따라간다.
    func renameRainbow(for item: BacklogItem) {
        guard let schedule, let event = event(for: item), event.title != item.title else { return }
        event.title = item.title
        schedule.updateEvent(event)
    }

    // MARK: - 무지개 → 할 일

    /// 이 줄에 이어진 할 일.
    func linkedTodo(for event: Event) -> BacklogItem? {
        guard let token = event.todoToken else { return nil }
        return todo(withToken: token)
    }

    /// 무지개에 그은 줄을 할 일로 가져온다. 이미 가져왔으면 그것을 그대로 돌려준다.
    /// 여기서 만든 할 일을 단계로 쪼개면, 덩어리진 일정이 실제로 손댈 수 있는 크기가 된다.
    @discardableResult
    func makeTodo(for event: Event) -> BacklogItem? {
        if let existing = linkedTodo(for: event) { return existing }
        guard let todoContext, let schedule else { return nil }

        let descriptor = FetchDescriptor<BacklogItem>()
        let maxIndex = (try? todoContext.fetch(descriptor))?.map(\.sortIndex).max() ?? -1

        let item = BacklogItem(title: event.title,
                               durationHours: max(0.5, event.hoursPerDay),
                               sortIndex: maxIndex + 1,
                               weekStartDate: Date.currentWeekStart)
        todoContext.insert(item)
        try? todoContext.save()

        event.todoToken = item.dragToken
        schedule.updateEvent(event)
        return item
    }

    // MARK: - 내부

    /// 이 앱에 저장된 일정만. (맥에서 비춰 온 미러는 읽기 전용이라 여기 끼면 안 된다.)
    private func storedEvents() -> [Event] {
        guard let context = eventContainer?.mainContext else { return [] }
        let descriptor = FetchDescriptor<Event>(sortBy: [SortDescriptor(\.startDate)])
        return (try? context.fetch(descriptor)) ?? []
    }

    /// 이 할 일에 이어진 줄.
    ///
    /// ⚠️ 하나라고 믿지 않는다. A 폰이 정한 기한이 B에 오기 전에 B에서도 같은 할 일에 기한을 정하면,
    ///    다리가 A 것을 받아 세우는 순간 B에 줄이 둘이다. 다리는 곧 사본 uuid가 작은 쪽 하나로 합치는데
    ///    (→ RainbowBridge 7번), 그 사이에 '먼저 찾은 것'을 고치면 지워질 쪽을 고친 셈이 된다.
    ///    그래서 다리가 남길 쪽을 같은 규칙으로 고른다.
    private func event(for item: BacklogItem) -> Event? {
        pick(storedEvents().filter { $0.todoToken == item.dragToken })
    }

    private func pick(_ events: [Event]) -> Event? {
        RainbowBridge.shared.preferred(among: events)
    }

    private func todo(withToken token: String) -> BacklogItem? {
        guard let todoContext else { return nil }
        let descriptor = FetchDescriptor<BacklogItem>(
            predicate: #Predicate { $0.dragToken == token }
        )
        return (try? todoContext.fetch(descriptor))?.first
    }
}

// MARK: - 기간 없는 할 일 → 오늘 무지개

extension Notification.Name {
    /// 무지개에서 할 일 묶음 줄을 눌렀다. 할 일 탭으로 넘어간다.
    static let openTodoTabRequested = Notification.Name("openTodoTabRequested")
    /// 무지개에서 날짜를 눌렀다. '하루' 탭으로 넘어가 그 날을 연다. object 는 그 날의 Date.
    static let openDayTabRequested = Notification.Name("openDayTabRequested")
    /// 할 일 화면의 무지개 단추 — 무지개를 시트로 연다 (탭은 없다).
    static let openRainbowRequested = Notification.Name("openRainbowRequested")
}

/// 기간을 안 정한 할 일을 **오늘 칸에 묶어서** 세운다.
///
/// 무지개는 기간이 있는 일만 그렸다. 그런데 날짜를 안 정했다고 안 해도 되는 일은 아니다.
/// 목록에 열두 개가 쌓여 있는 날은 무지개가 비어 있어도 가벼운 날이 아니다.
///
/// 하나씩 줄로 세우면 백로그 서른 개가 오늘을 서른 단계로 만든다. 그래서 **세 개에 한 줄,
/// 세 줄까지만** 세운다. 두 개까지는 안 선다 — 그 정도는 틈에 하는 일이다.
///
///   0~2개 → 없음 · 3~5개 → 1줄 · 6~8개 → 2줄 · 9개~ → 3줄 (마지막 줄이 나머지를 다 든다)
///
/// 만든 `Event`는 **스토어에 넣지 않는다** — 맥 계획 미러와 같은 임시 객체다
/// (→ WeekBlocksStore.loadVisualEvents). 레인 열쇠는 `todos:<줄 번호>`로 새긴다.
enum TodoRainbowBundle {
    static let perLine = 3
    static let maxLines = 3
    static let keyPrefix = "todos:"

    static func events(hours: [Double], on date: Date = Date()) -> [Event] {
        let lines = min(maxLines, hours.count / perLine)
        guard lines > 0 else { return [] }
        let day = Calendar.current.startOfDay(for: date)

        return (0..<lines).map { line in
            let from = line * perLine
            let to = line == lines - 1 ? hours.count : from + perLine
            let slice = hours[from..<to]
            let event = Event(
                title: String(localized: "할 일 \(slice.count)개"),
                startDate: day,
                endDate: day,
                color: "\(keyPrefix)\(line)",   // 실제 색은 배정된 레인이 정한다.
                hoursPerDay: slice.reduce(0, +),
                selectedWeekdays: nil,
                importance: .medium
            )
            event.mirrorKey = "\(keyPrefix)\(line)"
            return event
        }
    }
}

extension Event {
    /// 기간 없는 할 일을 묶은 줄인가 (→ TodoRainbowBundle). 고치거나 지울 수 없다.
    var isTodoBundle: Bool { mirrorKey?.hasPrefix(TodoRainbowBundle.keyPrefix) == true }
}

// MARK: - 날에 놓기 (새 디자인 → SeatPlacement.swift)

extension TodoEventBridge {
    /// 무지개 뷰모델. 할 일 화면이 '날 정하기'를 열 때 빈 시간을 읽으려고 쓴다.
    var scheduleModel: ScheduleViewModel? { schedule }

    /// 이 할 일의 줄에서 '하는 날'들 (기간 안, 최대 35일).
    private func doingDays(of event: Event) -> [Date] {
        let calendar = Calendar.current
        var result: [Date] = []
        var date = event.startDate
        let end = event.effectiveEndDate()
        while date <= end, result.count < 400 {
            if event.occursOn(date: date) { result.append(date) }
            guard let next = calendar.date(byAdding: .day, value: 1, to: date) else { break }
            date = next
        }
        return result
    }

    /// 하루를 더할 수 있는 줄인가. 요일 · 회차로 정해 둔 줄에는 하루만 더할 수 없다.
    private func isPatternLine(_ event: Event) -> Bool {
        event.weeklyPattern != nil && event.sessionsData == nil && !event.isInfinite
    }

    /// 이 할 일을 그날에 놓을 수 있는가.
    func canPlace(_ item: BacklogItem, on day: Date) -> Bool {
        guard let event = event(for: item) else { return true }
        guard isPatternLine(event) else { return false }
        return SeatPlacement.placing(on: day, period: (event.startDate, event.endDate), doing: doingDays(of: event)) != nil
    }

    /// 그날에 놓는다. 그날 그 일이 서고(하는 날) 빈 시간이 준다.
    @discardableResult
    func place(_ item: BacklogItem, on day: Date, hours: Double) -> Bool {
        guard let schedule else { return false }
        guard let event = event(for: item) else {
            return drawRainbow(for: item, from: day, to: day, hours: hours)
        }
        guard isPatternLine(event),
              let plan = SeatPlacement.placing(on: day, period: (event.startDate, event.endDate),
                                               doing: doingDays(of: event)) else { return false }
        event.startDate = plan.start
        event.endDate = plan.end
        event.weeklyPattern = plan.pattern
        event.selectedWeekdays = nil
        event.hoursPerDay = max(0.5, hours)
        schedule.updateEvent(event)
        schedule.dataRefreshTrigger = UUID()
        NotificationCenter.default.post(name: .todoPeriodDidChange, object: nil)
        return true
    }

    /// 놓은 것을 거둔다. 그날 하루짜리 줄이면 줄을 지운다.
    func takeBack(_ item: BacklogItem, from day: Date) async {
        guard let schedule, let event = event(for: item) else { return }
        guard isPatternLine(event),
              let plan = SeatPlacement.takingBack(from: day, period: (event.startDate, event.endDate),
                                                  doing: doingDays(of: event)) else {
            if event.startDate == event.endDate { _ = await clearRainbow(for: item) }
            return
        }
        event.weeklyPattern = plan.pattern
        schedule.updateEvent(event)
        schedule.dataRefreshTrigger = UUID()
        NotificationCenter.default.post(name: .todoPeriodDidChange, object: nil)
    }

    /// 할 일마다 놓아 둔 날들 (오늘부터). 목록의 '오늘 놓아 둔 일'과 줄 끝의 날짜가 여기서 나온다.
    func placedDaysByToken(today: Date = Date()) -> [String: [Date]] {
        var byToken: [String: [Event]] = [:]
        for event in storedEvents() {
            if let token = event.todoToken { byToken[token, default: []].append(event) }
        }
        return byToken.compactMapValues { events in
            guard let event = pick(events) else { return nil }
            let days = SeatPlacement.placedDays(period: (event.startDate, event.effectiveEndDate()),
                                                doing: doingDays(of: event), today: today)
            return days.isEmpty ? nil : days
        }
    }
}
