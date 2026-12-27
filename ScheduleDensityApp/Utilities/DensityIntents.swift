//
//  DensityIntents.swift
//  ScheduleDensityApp
//
//  "욕망의 무지개, 이번 주 제일 빽빽한 날 언제야?" — 앞으로 7일 중 일정이 가장 겹치는 날을 알려 준다.
//  주간 밀도 화면과 같은 계산(DensityCalculator)을 쓴다.
//
//  할 일도 Siri · Spotlight 가 알아보게 한다 — 아직 안 끝낸 최상위 할 일을 색인하고,
//  누르면 '할 일' 탭에서 그 할 일의 상세가 열린다.
//
//  "욕망의 무지개에 할 일 추가" — 앱을 열지 않고 목록 맨 위에 넣는다. 공유 익스텐션과 같은 길
//  (받은 상자 → TodoShareIntake)이라 넣는 규칙이 한 곳에만 있다. 맥(무지개 공방)의 같은 동작과 짝이다.
//  "남은 할 일" — 아직 안 끝낸 할 일들을 돌려준다. 할 일은 개인 기록이라 기기 잠금을 풀어야 돈다.
//

import AppIntents
import CoreSpotlight
import CoreTransferable
import Foundation
import SwiftData

struct BusiestDayIntent: AppIntent {
    static let title = LocalizedStringResource("가장 빽빽한 날", comment: "Siri: the busiest day of the coming week")
    static let description = IntentDescription(
        LocalizedStringResource("앞으로 7일 중 일정이 가장 겹치는 날을 알려 줍니다.", comment: "Siri: busiest day description")
    )

    @Dependency private var container: ModelContainer

    /// 그날(자정)을 돌려줘 단축어에서 캘린더 · 알림으로 이어 쓴다. 비어 있으면 nil.
    func perform() async throws -> some IntentResult & ReturnsValue<Date?> & ProvidesDialog {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        guard let weekEnd = calendar.date(byAdding: .day, value: 6, to: today) else { return .result(value: nil, dialog: "") }
        let events = (try? ModelContext(container).fetch(FetchDescriptor<Event>())) ?? []
        let week = DensityCalculator.calculateRangeDensity(from: today, to: weekEnd, events: events)
        guard let busiest = week.max(by: { $0.density < $1.density }), busiest.density > 0 else {
            return .result(value: nil, dialog: IntentDialog(LocalizedStringResource("앞으로 7일은 비어 있어요.", comment: "Siri: nothing scheduled this week")))
        }
        let day = busiest.date.formatted(.dateTime.month().day().weekday(.wide))
        return .result(value: calendar.startOfDay(for: busiest.date), dialog: IntentDialog(LocalizedStringResource("가장 빽빽한 날은 \(day)이에요. 일정 \(busiest.density)개가 겹쳐요.", comment: "Siri: busiest day. Arguments: date, number of overlapping events")))
    }
}

// MARK: - 할 일

/// 할 일 저장소. 일정 저장소와 같은 타입(ModelContainer)이라 감싸서 따로 넘긴다.
struct TodoStore: Sendable {
    let container: ModelContainer
}

/// Siri · Spotlight 에서 열어 달라는 할 일. TodoView 가 상세를 열고 비운다.
@MainActor @Observable
final class TodoRouter {
    static let shared = TodoRouter()
    /// 열 할 일의 dragToken.
    var token: String?
}

struct TodoEntity: AppEntity {
    static let typeDisplayRepresentation = TypeDisplayRepresentation(
        name: LocalizedStringResource("할 일", comment: "Siri/Spotlight: one to-do item")
    )
    static let defaultQuery = TodoQuery()

    /// dragToken — 기기와 맥 사이에서도 바뀌지 않는 문자열이다.
    let id: String
    let title: String

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(title: "\(title)")
    }

    init(_ item: BacklogItem) {
        id = item.dragToken
        title = item.title
    }
}

@available(iOS 18.0, *)
extension TodoEntity: IndexedEntity {}

/// 단축어에서 글로 넘기면 할 일 제목이 간다.
extension TodoEntity: Transferable {
    static var transferRepresentation: some TransferRepresentation {
        ProxyRepresentation(exporting: \.title)
    }
}

struct TodoQuery: EntityStringQuery {
    @Dependency private var store: TodoStore

    func entities(for identifiers: [String]) async throws -> [TodoEntity] {
        let wanted = Set(identifiers)
        return TodoLibrary.all(in: store.container).filter { wanted.contains($0.dragToken) }.map(TodoEntity.init)
    }

    func entities(matching string: String) async throws -> [TodoEntity] {
        TodoLibrary.open(in: store.container)
            .filter { $0.title.range(of: string, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
            .map(TodoEntity.init)
    }

    func suggestedEntities() async throws -> [TodoEntity] {
        TodoLibrary.open(in: store.container).prefix(20).map(TodoEntity.init)
    }
}

/// 앱을 열지 않고 할 일을 넣는다. 다른 앱이 넘긴 글(메모 한 줄 등)도 그대로 받는다.
struct AddTodoIntent: AppIntent {
    static let title = LocalizedStringResource("할 일 추가", comment: "Siri: add a to-do to this week's backlog")
    static let description = IntentDescription(
        LocalizedStringResource("할 일 목록 맨 위에 할 일을 넣습니다.", comment: "Siri: add to-do description (iPhone puts it at the top)")
    )
    static let openAppWhenRun = false
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Parameter(title: LocalizedStringResource("할 일", comment: "Siri: to-do text parameter"),
               description: LocalizedStringResource("이번 주 할 일로 넣을 내용", comment: "Siri: to-do text parameter description"),
               requestValueDialog: IntentDialog(LocalizedStringResource("무엇을 넣을까요?", comment: "Siri: ask for the to-do text")))
    var title: String

    @Dependency private var store: TodoStore

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<TodoEntity?> & ProvidesDialog {
        let text = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw $title.needsValueError() }
        guard TodoShareInbox.add(SharedTodoDraft(title: text)) else {
            return .result(value: nil, dialog: IntentDialog(LocalizedStringResource("할 일을 넣지 못했어요.", comment: "Siri: could not add the to-do")))
        }
        // 세이프 모드 · 임시(메모리) 저장소에서는 상자를 비우지 않는다 — 다음에 앱이 제대로 켜질 때 들어간다.
        var added: BacklogItem?
        if !LaunchSafety.isSafeMode, CloudDiagnostics.todoStoreMode != .memory {
            let context = store.container.mainContext
            TodoShareIntake.drain(into: context)
            added = TodoLibrary.open(in: store.container).first { $0.title == text }
        }
        return .result(value: added.map(TodoEntity.init),
                       dialog: IntentDialog(LocalizedStringResource("‘\(text)’을 이번 주 할 일에 넣었어요.", comment: "Siri: to-do added. Argument is the to-do text")))
    }
}

/// 아직 안 끝낸 할 일들. 목록과 같은 순서로 돌려준다.
struct OpenTodosIntent: AppIntent {
    static let title = LocalizedStringResource("남은 할 일", comment: "Siri: list the to-dos that are not done yet")
    static let description = IntentDescription(
        LocalizedStringResource("아직 끝내지 않은 할 일을 알려 줍니다.", comment: "Siri: open to-dos description")
    )
    static let authenticationPolicy: IntentAuthenticationPolicy = .requiresAuthentication

    @Dependency private var store: TodoStore

    func perform() async throws -> some IntentResult & ReturnsValue<[TodoEntity]> & ProvidesDialog {
        let open = TodoLibrary.open(in: store.container).map(TodoEntity.init)
        let dialog = open.isEmpty
            ? IntentDialog(LocalizedStringResource("남은 할 일이 없어요.", comment: "Siri: no open to-dos"))
            : IntentDialog(LocalizedStringResource("남은 할 일은 \(open.count)개예요. 맨 위는 ‘\(open[0].title)’이에요.", comment: "Siri: open to-dos. Arguments: count, first to-do title"))
        return .result(value: open, dialog: dialog)
    }
}

/// 할 일을 연다. Spotlight · Siri 결과를 누르면 여기로 온다.
struct OpenTodoIntent: OpenIntent {
    static let title = LocalizedStringResource("할 일 열기", comment: "Siri/Spotlight: open a to-do")
    static let description = IntentDescription(
        LocalizedStringResource("할 일을 열어 단계와 걸리는 시간을 봅니다.", comment: "Siri: open to-do description")
    )

    @Parameter(title: LocalizedStringResource("할 일", comment: "Siri/Spotlight: one to-do item"),
               description: LocalizedStringResource("열어 볼 할 일", comment: "Siri: to-do parameter description"))
    var target: TodoEntity

    init() {}

    @MainActor
    func perform() async throws -> some IntentResult {
        TodoRouter.shared.token = target.id
        return .result()
    }
}

enum TodoLibrary {
    static func all(in container: ModelContainer) -> [BacklogItem] {
        let descriptor = FetchDescriptor<BacklogItem>(sortBy: [SortDescriptor(\.sortIndex), SortDescriptor(\.createdAt)])
        return (try? ModelContext(container).fetch(descriptor)) ?? []
    }

    /// 아직 안 끝낸 최상위 할 일 (단계는 빼고).
    static func open(in container: ModelContainer) -> [BacklogItem] {
        all(in: container).filter { $0.parentToken == nil && !$0.isCompleted && !$0.title.isEmpty }
    }

    /// Spotlight 에 싣는 할 일을 지금 것에 맞춘다. 앱을 열 때와 뒤로 보낼 때 부른다.
    static func reindex(_ container: ModelContainer) async {
        guard #available(iOS 18.0, *) else { return }
        let entities = open(in: container).map(TodoEntity.init)
        let index = CSSearchableIndex.default()
        try? await index.deleteAppEntities(ofType: TodoEntity.self)
        try? await index.indexAppEntities(entities)
    }
}

// MARK: - Siri 문구

struct ScheduleDensityShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: BusiestDayIntent(),
            phrases: ["When am I busiest this week in \(.applicationName)", "What’s my busiest day in \(.applicationName)", "\(.applicationName) busiest day"],
            shortTitle: "Busiest Day",
            systemImageName: "chart.bar.fill"
        )
        AppShortcut(
            intent: AddTodoIntent(),
            phrases: ["Put something on my list in \(.applicationName)", "Add a to-do to \(.applicationName)", "New to-do in \(.applicationName)"],
            shortTitle: "Add To-Do",
            systemImageName: "plus.circle"
        )
        AppShortcut(
            intent: OpenTodosIntent(),
            phrases: ["What’s left to do in \(.applicationName)", "\(.applicationName) to-do list"],
            shortTitle: "To-Dos Left",
            systemImageName: "checklist"
        )
        AppShortcut(
            intent: OpenTodoIntent(),
            phrases: ["Open \(\.$target) in \(.applicationName)"],
            shortTitle: "Open To-Do",
            systemImageName: "square.and.pencil"
        )
    }
}
