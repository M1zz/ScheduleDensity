//
//  WeekBlocksStore.swift
//  ScheduleDensityApp
//
//  Mac '무지개 공방(WeekBlocks)'이 같은 iCloud(private DB)에 저장한 주간 계획을 읽어
//  iOS 밀도 시각화용 Event(메모리 전용)로 변환하는 서비스.
//
//  설계 원칙:
//   - 기존 Event 스토어(ScheduleDensityApp.swift)와 **완전히 분리된** 별도 ModelContainer.
//     서로 영향 없음. 출시된 로컬 Event 데이터는 건드리지 않는다.
//   - loadVisualEvents가 만든 Event는 **절대 SwiftData에 insert하지 않는다**
//     (시각화 입력용 임시 객체).
//   - 변환은 의존성 없는 순수 코어 WeekBlocksAdapter를 재사용.
//
//  ⚠️ **다시 읽기 전용이다.** 2026-08에 '할 일을 오늘로 배정'을 위해 PlanBlock 쓰기가
//     들어왔다가 걷어냈다. 두 가지 이유다:
//
//     1. **뜻이 틀렸다.** 그 쓰기는 마감이 오늘인 할 일을 맥의 오늘 칸에 자동으로
//        올렸다. 그런데 '마감이 오늘까지'와 '오늘 하기로 했다'는 다른 일이다.
//        앞의 것은 밖에서 온 제약이고 뒤의 것은 사람이 한 약속이다. 앱이 제약을
//        약속으로 바꿔 적으면, 사람은 약속한 적이 없는데 계획표에는 약속이 서 있다.
//        (마감이 3주 뒤인 일은 3주 내내 오늘 칸에 못 올라오는 문제도 같은 뿌리다.)
//
//     2. **맥의 데이터를 지웠다.** 되돌리는 길이 `unassign(title:)`이었는데, 같은 날
//        같은 제목이면 **맥에서 사람이 손으로 만든 블록까지** 지웠다. 이 앱의 PlanBlock
//        모델에는 맥에 있는 필드 13개(전파 계약)가 없어서, 지워진 것이 무엇이었는지
//        알 수도 없었다.
//
//     '언제 손댈지'는 맥이 정하고, 이 앱은 그걸 **읽어서 보여준다.** 폰에서 약속을
//     잡는 길은 나중에 PlanBlock에 안정적인 열쇠(할 일의 dragToken)가 실린 뒤에 연다 —
//     제목으로 맞추는 한 어떤 쓰기도 남의 블록을 건드릴 수 있다.
//

import Foundation
import SwiftData
import SwiftUI

extension Notification.Name {
    /// iOS에서 WeekBlocks 계획(PlanBlock)을 직접 바꿨을 때 보낸다.
    /// CloudKit 원격 변경 알림은 같은 프로세스의 로컬 저장에는 오지 않으므로,
    /// 밀도 화면이 즉시 다시 그리도록 직접 알린다.
    static let weekBlocksPlanDidChange = Notification.Name("weekBlocksPlanDidChange")
}

final class WeekBlocksStore {
    /// 앱 전체에서 공유하는 인스턴스.
    /// 같은 store 파일에 ModelContainer를 두 개 열면 조정자가 갈라져 쓰기가 서로 안 보인다.
    static let shared = WeekBlocksStore()
    /// Mac WeekBlocks가 쓰는 CloudKit private 컨테이너 ID (양쪽 정확히 일치해야 함).
    static let containerID = "iCloud.com.devkoan.ScheduleDensity"

    /// 로컬 미러의 store 파일 이름(확장자 제외).
    /// 이 앱이 iCloud로 오가는 **단 하나의** 스토어 파일.
    ///
    /// ⚠️ 예전에는 이 미러(루틴·계획)와 할 일이 **서로 다른 스토어**로 갈라져 있었다.
    ///    Core Data는 한 컨테이너에 여러 스토어를 미러링하는 것을 데이터베이스 범위가
    ///    서로 다를 때만(private/public/shared) 지원한다. private 하나에 둘을 붙이면
    ///    한쪽이 조용히 진다 — 실제로 미러만 오가고 **할 일은 양방향으로 한 톨도
    ///    안 건너왔다**(맥 1개 / 아이폰 4개로 갈라져 있었다).
    ///    그래서 둘을 한 스토어로 합쳤다. **다시 갈라놓지 말 것.**
    ///
    ///    파일은 할 일이 들어 있던 쪽(WeekBlocksTodos)을 쓴다 — 그 할 일이 이 기기에만
    ///    있는 유일본이라 옮기지 않고 그 자리에 두는 것이 가장 안전하다.
    ///    루틴·계획은 어차피 iCloud에서 다시 내려온다.
    static let storeName = "WeekBlocksTodos"

    /// 갈라져 있던 시절의 미러 파일. 이제 열지 않는다 (리셋만 이 이름을 겨눈다).
    private static let legacyMirrorStoreName = "WeekBlocksMirror"

    /// 미러를 통째로 버리고 CloudKit에서 다시 받아야 할 때 올리는 토큰.
    ///
    /// CloudKit 환경(Development ↔ Production)이 바뀌면 기존 미러에 남아 있는 존 정보와
    /// 변경 토큰이 새 환경과 맞지 않아 동기화가 조용히 멈춘다. 이 값을 바꾸면 다음 실행에
    /// 미러 파일을 지우고 처음부터 다시 내려받는다.
    ///
    /// ⚠️ 이제 이 store에 iOS가 직접 쓴다(오늘로 배정). 미러를 지우면 **아직 CloudKit에
    ///    올라가지 않은 배정이 유실된다.** 예전처럼 "지워도 안전한 파생 데이터"가 아니다.
    ///    토큰을 올리기 전에 정말 필요한 상황인지 확인할 것.
    private static let mirrorResetToken = "production-2026-07"
    private static let mirrorResetKey = "weekBlocksMirror.resetToken"

    /// WeekBlocks 모델 전용 읽기 컨테이너. 실패 시 nil(미로그인·권한·entitlement 불일치 등).
    private let container: ModelContainer?

    /// 컨테이너 생성이 실패했을 때의 사유. 화면이 그냥 비어 보이는 것과
    /// 연동 자체가 끊긴 것을 구분하기 위해 보관한다.
    private(set) var lastErrorDescription: String?

    /// 루틴·계획·할 일이 **한 스토어**에 함께 산다. 맥 '무지개 공방'과 같은 여섯 타입이다.
    /// ⚠️ `ProMark`는 일곱 번째 타입이다 — "한쪽에서 샀다"는 표 (→ ProMark.swift).
    /// ⚠️ `Project`는 할 일을 끝이 있는 일로 묶는다 (→ BacklogCategory.swift). 맥에도 같이 있다.
    /// ⚠️ `RainbowEvent`는 아홉 번째 — 아이폰 무지개 일정을 맥과 함께 쓰는 사본 (→ RainbowEvent.swift).
    /// ⚠️ `DeletionMark`는 열 번째 — 사람이 지운 것의 표 (→ DeletionMark.swift).
    ///    맥 스토어의 같은 목록과 **글자 하나까지 같아야 한다.**
    static let schema = Schema([Routine.self, PlanBlock.self, BacklogItem.self,
                                RoutineOccurrence.self, BacklogCategory.self, QuotaPlacement.self,
                                ProMark.self, Project.self, RainbowEvent.self, DeletionMark.self])

    /// 앱 전체가 함께 쓰는 단 하나의 컨테이너. 할 일 화면도 이것을 꽂아 쓴다.
    /// (→ ScheduleDensityApp.todoContainer)
    /// 이 스토어의 파일들 (→ DataVault). ModelConfiguration(storeName, groupContainer: .none)이 두는 자리.
    static var storeFileURLs: [URL] {
        let base = URL.applicationSupportDirectory.appending(path: "\(storeName).store")
        return ["", "-wal", "-shm"].map { URL(fileURLWithPath: base.path + $0) }
    }

    static let sharedContainer: ModelContainer? = {
        // 시험이 띄운 실행은 메모리 안에서만 — 디스크의 스토어도 iCloud 도 건드리지 않는다 (→ LaunchEnvironment).
        if LaunchEnvironment.isUITesting {
            CloudDiagnostics.todoStoreMode = .memory
            let memory = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            return try? ModelContainer(for: schema, configurations: [memory])
        }
        // 열기 **전에** 파일을 통째로 떠 둔다 — 업데이트 뒤 첫 실행이면 반드시 (→ DataVault.swift).
        DataVault.copyStoreFilesBeforeOpen(storeFileURLs)
        resetMirrorIfTokenChanged()
        do {
            let container = try makeContainer(schema)
            CloudDiagnostics.todoStoreMode = .cloud
            AppLog.store.notice("✅ [WeekBlocks] 컨테이너 준비됨 — 한 스토어(\(storeName)), container=\(containerID)")
            return container
        } catch {
            AppLog.store.warning("⚠️ [WeekBlocks] CloudKit 컨테이너 실패, 로컬 전용으로 전환: \(String(describing: error), privacy: .public)")
            CloudDiagnostics.todoStoreMode = .localOnly
            CloudDiagnostics.todoStoreError = String(describing: error)
            let local = ModelConfiguration(storeName, schema: schema,
                                           groupContainer: .none, cloudKitDatabase: .none)
            return try? ModelContainer(for: schema, configurations: [local])
        }
    }()

    init() {
        self.container = Self.sharedContainer
        if self.container == nil {
            self.lastErrorDescription = CloudDiagnostics.todoStoreError ?? String(localized: "컨테이너 생성 실패")
            AppLog.store.warning("⚠️ [WeekBlocks] 컨테이너 없음 — 계획도 할 일도 읽지 못한다")
        }
    }

    private static func makeContainer(_ schema: Schema) throws -> ModelContainer {
        // ⚠️ 반드시 별도 store 파일을 지정한다. 이름을 비우면 Event 스토어와 같은
        //    default.store 로 떨어져 한 파일에서 충돌한다(ZEVENT 손상·CloudKit 미러링 오염).
        // ⚠️ groupContainer: .none — App Group entitlement(위젯용)가 붙으면 SwiftData
        //    기본 저장 위치가 App Group 컨테이너로 바뀐다. resetMirrorIfTokenChanged가
        //    지우는 경로(FileManager 기준 앱 샌드박스)와 어긋나 미러 리셋이 무력화된다.
        let config = ModelConfiguration(
            storeName,
            schema: schema,
            groupContainer: .none,
            cloudKitDatabase: .private(containerID)
        )
        return try ModelContainer(for: schema, configurations: [config])
    }

    /// 갈라져 있던 시절의 미러 파일을 치운다. 컨테이너를 만들기 **전에** 호출해야 한다.
    ///
    /// ⚠️ 지우는 대상은 이제 쓰지 않는 `WeekBlocksMirror`뿐이다.
    ///    합쳐진 스토어(WeekBlocksTodos)는 **절대 지우지 않는다** — 그 안의 할 일이
    ///    iCloud에 아직 없는 유일본일 수 있다.
    private static func resetMirrorIfTokenChanged() {
        let defaults = UserDefaults.standard
        guard defaults.string(forKey: mirrorResetKey) != mirrorResetToken else { return }

        let fm = FileManager.default
        guard let supportURL = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else {
            // 경로를 못 구하면 토큰을 세우지 않고 다음 실행에 재시도한다.
            AppLog.store.warning("⚠️ [WeekBlocks] Application Support 경로를 찾지 못해 미러 리셋을 건너뜀")
            return
        }

        // SwiftData가 store 옆에 만드는 부속 파일까지 함께 치워야 잔여 상태가 남지 않는다.
        // ⚠️ 지우지 않고 금고로 옮긴다 (→ DataVault.swift). 못 옮기면 그대로 두고 다음 실행에 다시 본다.
        let targets = ["\(legacyMirrorStoreName).store",
                       "\(legacyMirrorStoreName).store-wal",
                       "\(legacyMirrorStoreName).store-shm"].map { supportURL.appendingPathComponent($0) }
        let removed = targets.filter { fm.fileExists(atPath: $0.path) }.map(\.lastPathComponent)
        guard DataVault.moveStoreFilesAside(targets, reason: "mirror-reset") else {
            AppLog.store.warning("⚠️ [WeekBlocks] 미러 파일을 금고로 옮기지 못했다 — 그대로 둔다")
            return
        }

        defaults.set(mirrorResetToken, forKey: mirrorResetKey)
        let removedList = removed.isEmpty ? "없음(새 설치)" : removed.joined(separator: ", ")
        AppLog.store.notice("🧹 [WeekBlocks] 미러 리셋(token=\(mirrorResetToken)) — 삭제: \(removedList, privacy: .public)")
    }

    /// 컨테이너가 준비되었는지(=연동 가능 상태인지).
    var isAvailable: Bool { container != nil }

    // MARK: - 계획 읽기

    /// 그 날 계획에 올라 있는 블록들의 제목.
    ///
    /// 이제 여기 들어오는 것은 **사람이 맥에서 잡은 약속뿐이다.** 이 앱이 마감을 보고
    /// 자동으로 올리던 그림자는 없앴다(위 헤더 참조). 위젯 배지가 이 값을 쓴다.
    ///
    /// ⚠️ 제목으로 맞추므로 같은 제목의 할 일이 둘이면 배지가 함께 켜진다(알려진 한계).
    ///    할 일과 블록을 잇는 열쇠가 스키마에 생기면 그때 정확해진다.
    func titlesAssigned(to date: Date = Date()) -> Set<String> {
        guard let container else { return [] }
        let key = Self.dayKey(for: date)
        let context = ModelContext(container)
        // 잠긴 맥에서 만든 것은 세지도 그리지도 않는다 (→ TodoSharing.swift).
        let blocks = ((try? context.fetch(FetchDescriptor<PlanBlock>())) ?? [])
            .filter(TodoSharing.isVisible)
        return Set(blocks.filter { Self.matches($0, key: key) }.map(\.title))
    }

    /// 시각을 정해 둔 계획 전부 (→ EventStartReminder). 회사 같은 루틴 안에 넣은 것도 든다.
    /// 종일 · 시각 미정 · 이미 돌아본 것은 뺀다.
    @MainActor
    func timedPlans() -> [EventStartReminder.Plan] {
        container.map { Self.timedPlans(in: ModelContext($0)) } ?? []
    }

    @MainActor
    static func timedPlans(in context: ModelContext) -> [EventStartReminder.Plan] {
        EventStartReminder.plans(in: context, skipping: isStaleCalendarCopy)
    }

    // MARK: - 사람이 놓은 것만 쓴다

    /// **사람이 할 일을 타임라인의 한 시각에 끌어 놓았다** — 그 날 그 시각에 계획 블록 하나를 세운다.
    ///
    /// 아래 '쓰지 않는다'가 막은 것은 앱이 마감을 보고 **스스로** 약속을 적는 일이다.
    /// 이것은 사람이 손으로 시각을 고른 약속이라 맥에서 끌어 놓는 것과 같다 (→ 맥 ContentView.placePlan).
    /// 새로 만들기만 한다. 지우는 길은 사람이 그 블록을 짚었을 때뿐이다 (→ returnToTodos).
    @MainActor
    @discardableResult
    func placeTodo(token: String, on date: Date, at hour: Double) -> PlanBlock? {
        guard let context = container?.mainContext else { return nil }
        let items = (try? context.fetch(FetchDescriptor<BacklogItem>(predicate: #Predicate { $0.dragToken == token }))) ?? []
        guard let item = items.first else { return nil }
        // 걸리는 시간을 안 정한 일은 한 시간으로 세운다 — 맥에서 새 블록을 만들 때와 같은 값. 놓은 뒤 늘이고 줄인다.
        let hours = item.durationHours > 0 ? max(0.25, item.durationHours) : 1
        let start = min(max(0, (hour * 4).rounded() / 4), 24 - hours)
        let key = Self.dayKey(for: date)
        let block = PlanBlock(day: DayOfWeek(rawValue: key.day) ?? .mon,
                              timeBand: .containing(start),
                              durationHours: hours,
                              title: item.title,
                              successCriteria: "",
                              deliverable: "",
                              weekStartDate: key.weekStart,
                              startHour: start)
        context.insert(block)
        try? context.save()
        NotificationCenter.default.post(name: .weekBlocksPlanDidChange, object: nil)
        return block
    }

    /// **타임라인에 놓은 것을 할 일로 되돌린다.** 제목이 아니라 사람이 짚은 그 블록 하나만 지운다.
    @MainActor
    @discardableResult
    func returnToTodos(_ id: PersistentIdentifier) -> Bool {
        guard let context = container?.mainContext, Self.returnToTodos(id, in: context) else { return false }
        NotificationCenter.default.post(name: .weekBlocksPlanDidChange, object: nil)
        return true
    }

    static func returnToTodos(_ id: PersistentIdentifier, in context: ModelContext) -> Bool {
        let blocks = (try? context.fetch(FetchDescriptor<PlanBlock>())) ?? []
        let todos = (try? context.fetch(FetchDescriptor<BacklogItem>())) ?? []
        // 카드를 띄워 둔 사이 맥에서 무언가 적었을 수 있어, 지우기 직전에 한 번 더 본다.
        guard let block = blocks.first(where: { $0.persistentModelID == id }),
              block.canReturn(to: todos) else { return false }
        context.delete(block)
        do { try context.save() } catch {
            context.rollback()
            return false
        }
        return true
    }

    /// 블록이 하루 안에 선 자리. 옮긴 것을 되돌리려면 옮기기 전 자리를 그대로 알아야 한다
    /// (시각 없이 시간대로만 서 있던 블록은 `startHour` 가 -1 이다).
    struct BlockPlace: Hashable {
        var startHour: Double
        var timeBandRaw: String
    }

    /// **놓은 블록을 같은 날의 다른 시각으로 옮긴다.** 맥에서 끌어 옮기는 것과 같은 일이다 (→ 맥 SegmentActions.move).
    /// 옮기기 전 자리를 돌려준다 — 못 옮겼으면 nil.
    @MainActor
    @discardableResult
    func moveBlock(_ id: PersistentIdentifier, to hour: Double) -> BlockPlace? {
        guard let context = container?.mainContext,
              let from = Self.moveBlock(id, to: hour, in: context) else { return nil }
        NotificationCenter.default.post(name: .weekBlocksPlanDidChange, object: nil)
        return from
    }

    /// 옮긴 것을 옮기기 전 자리로 되돌린다.
    @MainActor
    @discardableResult
    func restoreBlock(_ id: PersistentIdentifier, to place: BlockPlace) -> Bool {
        guard let context = container?.mainContext, Self.setPlace(id, place, in: context) != nil else { return false }
        NotificationCenter.default.post(name: .weekBlocksPlanDidChange, object: nil)
        return true
    }

    static func moveBlock(_ id: PersistentIdentifier, to hour: Double, in context: ModelContext) -> BlockPlace? {
        guard let block = movableBlock(id, in: context) else { return nil }
        // 하루 끝을 넘지 않게 앞으로 당긴다 — 놓을 때와 같은 셈 (→ placeTodo).
        let start = min(max(0, hour), max(0, 24 - block.durationHours))
        // 시각이 시간대를 따라와야 맥 요일 칸의 '아침/오후/저녁'이 거짓말을 하지 않는다.
        return setPlace(id, BlockPlace(startHour: start, timeBandRaw: TimeBand.containing(start).rawValue), in: context)
    }

    /// 자리를 적고, 적기 전 자리를 돌려준다.
    static func setPlace(_ id: PersistentIdentifier, _ place: BlockPlace, in context: ModelContext) -> BlockPlace? {
        guard let block = movableBlock(id, in: context) else { return nil }
        let from = BlockPlace(startHour: block.startHour, timeBandRaw: block.timeBandRaw)
        block.startHour = place.startHour
        block.timeBandRaw = place.timeBandRaw
        do { try context.save() } catch {
            context.rollback()
            return nil
        }
        return from
    }

    private static func movableBlock(_ id: PersistentIdentifier, in context: ModelContext) -> PlanBlock? {
        let blocks = (try? context.fetch(FetchDescriptor<PlanBlock>())) ?? []
        return blocks.first { $0.persistentModelID == id && $0.canMove }
    }

    // MARK: - 쓰지 않는다
    //
    // **이 앱은 맥의 계획표에 아무것도 올리지 않는다.** 여기 있던 assign/unassign/
    // syncToday 를 걷어냈다. 이미 아무도 안 부르는 죽은 코드였지만, 남겨 두면
    // "그때는 이렇게 했었지" 하고 다시 불리는 자리가 된다.
    //
    // 폰에서 적은 것은 맥의 **할 일 목록(BacklogItem)에만** 들어간다. 그것이 언제
    // 어느 칸에 놓일지는 맥에서 사람이 정한다 — 마감이 오늘이라는 사실과 오늘 하기로
    // 했다는 약속은 다른 일이고, 앱이 앞의 것을 뒤의 것으로 바꿔 적으면 사람은
    // 약속한 적이 없는데 계획표에 약속이 서 있게 된다 (→ 이 파일 머리말).
    //
    // ⚠️ 다시 열더라도 제목으로 맞추지 말 것. PlanBlock 에 할 일의 dragToken 같은
    //    안정적인 열쇠가 실린 뒤에 연다. 제목으로 맞추는 한 어떤 쓰기도 맥에서 사람이
    //    손으로 만든 블록을 건드릴 수 있다.

    // MARK: - 날짜 열쇠

    /// (그 주 월요일 00:00, 월=0 기준 요일).
    private static func dayKey(for date: Date) -> (weekStart: Date, day: Int) {
        var cal = Calendar(identifier: .iso8601)
        cal.firstWeekday = 2
        let weekday = cal.component(.weekday, from: date)   // 1=일 … 7=토
        return (date.weekStart(), (weekday + 5) % 7)        // 월=0 … 일=6
    }

    private static func matches(_ block: PlanBlock, key: (weekStart: Date, day: Int)) -> Bool {
        block.dayRaw == key.day
            && Calendar.current.isDate(block.weekStartDate, inSameDayAs: key.weekStart)
    }


    // MARK: - 하루 읽기 (타임라인용)

    /// 그 날 하루를 그리는 데 필요한 모든 것. 맥 타임라인과 같은 입력이다.
    struct DayInput {
        var fixedRoutines: [Routine] = []
        var quotaRoutines: [Routine] = []
        /// 맥에서 그날만 뺀 고정 루틴. 시계에는 안 서고 종일 줄에 흐리게 선다 — 맥이 유령 블록으로
        /// 보여 주는 것을 아이폰에서만 지우면 두 화면이 다른 하루를 말한다(합집합).
        var hiddenRoutines: [Routine] = []
        var blocks: [PlanBlock] = []
        var routineStartOverride: [String: Double] = [:]
        var quotaPlacement: [String: [Int: Double]] = [:]
        var quotaHidden: [String: Set<Int>] = [:]
        /// 맥 데이터를 아예 못 읽는 상태(iCloud 미로그인 등).
        var isAvailable = false
    }

    /// 그 날짜의 루틴·계획·요일별 배치를 한 번에 읽는다.
    /// 맥에서 그날 뺀 고정 루틴은 시계에서 빼고 `hiddenRoutines`로 따로 준다 —
    /// 맥이 유령 블록으로 남겨 보여 주는 것이라 아이폰도 흐리게나마 보여 준다.
    func dayInput(for date: Date) -> DayInput {
        guard let container else { return DayInput() }
        let key = Self.dayKey(for: date)
        let context = ModelContext(container)

        // ⚠️ 잠긴 맥에서 만든 계획·루틴은 여기서 걸러진다. 하루를 그리는 입력이
        //    전부 이 두 줄에서 나오므로, 이 자리 하나면 화면 어디로도 안 샌다.
        let allRoutines = ((try? context.fetch(FetchDescriptor<Routine>())) ?? [])
            .filter(TodoSharing.isVisible)
        let allBlocks = ((try? context.fetch(FetchDescriptor<PlanBlock>())) ?? [])
            .filter(TodoSharing.isVisible)
        let occurrences = (try? context.fetch(FetchDescriptor<RoutineOccurrence>())) ?? []
        let placements = (try? context.fetch(FetchDescriptor<QuotaPlacement>())) ?? []

        let dayOccurrences = occurrences.filter {
            $0.dayRaw == key.day && Calendar.current.isDate($0.weekStartDate, inSameDayAs: key.weekStart)
        }
        let dayPlacements = placements.filter {
            $0.dayRaw == key.day && Calendar.current.isDate($0.weekStartDate, inSameDayAs: key.weekStart)
        }

        var input = DayInput()
        input.isAvailable = true

        // 고정 루틴은 그 주·요일에 배치(occurrence)가 있는 것만 선다.
        // 배치 기록이 아예 없는 주라면 루틴의 요일 마스크로 판단한다(맥이 아직 만들지 않은 주).
        let hasOccurrences = !dayOccurrences.isEmpty
        let hiddenNames = Set(dayOccurrences.filter(\.hidden).map(\.routineName))
        let placedNames = Set(dayOccurrences.filter { !$0.hidden }.map(\.routineName))
        let weekday = DayOfWeek(rawValue: key.day) ?? .mon

        for routine in allRoutines {
            switch routine.kind {
            case .fixed:
                if hiddenNames.contains(routine.name) {
                    input.hiddenRoutines.append(routine)
                    continue
                }
                let onThisDay = hasOccurrences
                    ? placedNames.contains(routine.name)
                    : routine.selectedDays.contains(weekday)
                if onThisDay { input.fixedRoutines.append(routine) }
            case .quota:
                input.quotaRoutines.append(routine)
            }
        }

        for occurrence in dayOccurrences where occurrence.startHourOverride >= 0 {
            input.routineStartOverride[occurrence.routineName] = occurrence.startHourOverride
        }
        for placement in dayPlacements {
            if placement.hidden {
                input.quotaHidden[placement.routineName, default: []].insert(placement.sessionIndex)
            } else {
                input.quotaPlacement[placement.routineName, default: [:]][placement.sessionIndex] = placement.startHour
            }
        }

        input.blocks = allBlocks.filter { Self.matches($0, key: key) && !Self.isStaleCalendarCopy($0) }
        return input
    }

    /// WeekBlocks 계획 → 밀도 시각화용 Event 배열(메모리 전용).
    /// **루틴은 종류를 가리지 않고 전부 제외**하고, 계획 블록은 '루틴 안' 것까지 전부 넘긴다.
    /// 컨테이너가 없거나 데이터가 비어 있으면 빈 배열.
    /// 미러가 지금 들고 있는 것. 설정 > 동기화 진단이 그대로 보여준다.
    /// 0/0이면 맥에서 아무것도 안 내려온 것 — 계정이 다르거나 iCloud가 안 붙은 것이다.
    func mirrorCounts() -> (routines: Int, blocks: Int) {
        guard let container else { return (0, 0) }
        let context = ModelContext(container)
        // 세는 것도 보이는 것만 센다 — 화면에 안 나오는데 숫자만 올라가면
        // "왜 안 보이지"가 된다. (fetchCount로는 못 거르므로 fetch해서 센다.)
        let routines = ((try? context.fetch(FetchDescriptor<Routine>())) ?? [])
            .filter(TodoSharing.isVisible).count
        let blocks = ((try? context.fetch(FetchDescriptor<PlanBlock>())) ?? [])
            .filter(TodoSharing.isVisible).count
        return (routines, blocks)
    }

    /// 캘린더에서 옮겨 간 일정인데 맥이 아직 블록을 안 옮겼다 → 화면에서 뺀다 (→ CalendarMirror.isStale).
    /// 캘린더를 비추고 있을 때(Pro)만 — 안 비추면 블록이 유일한 표시라 빼면 아예 사라진다.
    static func isStaleCalendarCopy(_ block: PlanBlock) -> Bool {
        guard ProEntitlement.allows(.calendarImport), let key = block.calendarEventID else { return false }
        return CalendarMirror.shared.isStale(calendarEventID: key)
    }

    /// 맥 계획표에 옮겨 적힌 블록들 → 캘린더 미러가 두 번 세지 않을 목록
    /// (→ CalendarMirror.PlannedCopies).
    ///
    /// 종일 블록(시각 없음, `startHour < 0`)도 넣는다. 예전에는 빼서, 맥이 가져온 종일 일정
    /// (연차·휴가 같은 것)이 아이폰에서는 맥 블록 하나 + 캘린더 한 줄로 두 번 섰다.
    /// 종일은 시작 분 대신 `PlannedCopies.allDayMinute`로 같은 날 · 같은 제목을 맞춘다.
    func plannedCalendarCopies() -> CalendarMirror.PlannedCopies {
        guard let container else { return .init() }
        let context = ModelContext(container)
        let blocks = ((try? context.fetch(FetchDescriptor<PlanBlock>())) ?? [])
            .filter(TodoSharing.isVisible)
        var copies = CalendarMirror.PlannedCopies()
        for block in blocks {
            if let id = block.calendarEventID { copies.ids.insert(id) }
            guard let day = Calendar.current.date(byAdding: .day, value: block.dayRaw, to: block.weekStartDate)
            else { continue }
            let minute = block.startHour < 0
                ? CalendarMirror.PlannedCopies.allDayMinute
                : Int((block.startHour * 60).rounded())
            copies.slots.insert(CalendarMirror.PlannedCopies.slot(day: day, minute: minute, title: block.title))
        }
        return copies
    }

    /// 기간을 안 정한, 아직 안 끝낸 할 일들의 예상 시간. 무지개 오늘 칸에 묶어서 선다
    /// (→ `TodoRainbowBundle`).
    ///
    /// 단계 줄은 세지 않는다 — 쪼갠 일은 뿌리 하나가 한 일이다. 단계까지 세면 잘게
    /// 쪼갤수록 오늘이 진해져서, 손대기 쉽게 만든 일이 도리어 무거워 보인다.
    ///
    /// - Parameter linkedTokens: 이미 무지개에 제 줄이 있는 할 일. 두 번 세지 않는다.
    func undatedOpenTodoHours(excluding linkedTokens: Set<String>) -> [Double] {
        guard let container else { return [] }
        let context = ModelContext(container)
        let items = (try? context.fetch(FetchDescriptor<BacklogItem>(
            predicate: #Predicate { !$0.isCompleted && $0.parentToken == nil },
            sortBy: [SortDescriptor(\.sortIndex)]))) ?? []
        return items
            .filter { TodoSharing.isVisible($0) && !linkedTokens.contains($0.dragToken) }
            .map(\.durationHours)
    }

    func loadVisualEvents(rangeStart: Date, rangeEnd: Date) -> [Event] {
        guard let container else {
            AppLog.store.error("⛔️ [WeekBlocks] 컨테이너 없음 — 계획을 읽지 않음. 사유: \(self.lastErrorDescription ?? "알 수 없음", privacy: .public)")
            return []
        }
        let context = ModelContext(container)

        let routines = ((try? context.fetch(FetchDescriptor<Routine>())) ?? [])
            .filter(TodoSharing.isVisible)
        let blocks = ((try? context.fetch(FetchDescriptor<PlanBlock>())) ?? [])
            .filter { TodoSharing.isVisible($0) && !Self.isStaleCalendarCopy($0) }

        // 어디서 비는지 한 줄로 판별하기 위한 계측:
        //  - 0/0 이면 미러가 아직 안 내려왔거나(첫 동기화 대기) CloudKit 환경/계정이 다른 것.
        //  - 값이 있는데 화면이 비면 날짜 범위 문제.
        AppLog.store.debug("📥 [WeekBlocks] 미러 조회: routines=\(routines.count)(전부 무지개에서 제외), blocks=\(blocks.count), 범위=\(rangeStart)~\(rangeEnd)")

        // 루틴은 종류를 가리지 않고 전부 무지개에서 뺀다.
        //  - 고정(수면·운동 등): 매주 같은 자리에 똑같이 깔린다.
        //  - 쿼터(식사 등): 시각이 유연해서 7일 평균 부하 밴드로 온 요일에 깔린다.
        // 어느 쪽이든 매일 똑같이 바닥에 깔려, 정작 봐야 할 '이번 주에 정한 일'의 밀도를 덮는다.
        // 맥 '무지개 공방' 타임라인에는 그대로 남는다 — iOS 무지개에서만 걸러낸다.
        // (어댑터의 루틴 변환은 그대로 두고 여기서 안 넘기기만 한다 — 되살리기 쉽게.)
        let routineInputs: [WBRoutineInput] = []

        // 루틴 말고는 전부 센다. '루틴 안' 일정(출퇴근길 강의 등)도 넣는다 —
        // 자유 시간은 안 깎아도 그날 해야 할 일이라는 건 같다. 무지개는 시간표가 아니라
        // '그날 나를 붙잡는 일이 몇 개인가'를 보는 자리다.
        let blockInputs: [WBBlockInput] = blocks.map { b in
            WBBlockInput(
                sourceID: String(describing: b.persistentModelID),
                title: b.title,
                weekStartDate: b.weekStartDate,
                dayOffset: b.day.rawValue,
                durationHours: b.durationHours
            )
        }

        let visual = WeekBlocksAdapter.makeVisualEvents(
            routines: routineInputs,
            blocks: blockInputs,
            // 루틴을 안 넘기므로 반복을 펼칠 기준일·주 수는 결과에 영향이 없다.
            referenceDate: rangeStart,
            weeks: 1
        )

        let withinRoutine = blocks.filter(\.withinRoutine).count
        AppLog.store.debug("🧮 [WeekBlocks] 변환 결과: 시각화 이벤트=\(visual.count) (계획 \(blockInputs.count)개, 그중 '루틴 안' \(withinRoutine)개)")

        // WBVisualEvent → Event (insert 금지, 시각화 입력용 임시 객체)
        //
        // ⚠️ 스토어에 안 넣은 객체는 `persistentModelID`가 전부 같은 글자다. 레인을 찾는 열쇠를
        //    그것으로 두면 미러 열 개가 한 열쇠를 나눠 갖고, 화면은 마지막 하나의 레인에 다 그린다
        //    (→ `Event.laneKey`). 그래서 **출처 블록의 이름**을 그대로 새겨 준다 —
        //    목록 순서가 바뀌어도, 다시 구워도 같은 값이고, 하루 화면이 같은 열쇠로 색을 찾는다.
        return visual.map { v in
            let event = Event(
                title: v.title,
                startDate: v.startDate,
                endDate: v.endDate,
                color: v.colorHex,
                hoursPerDay: v.hoursPerDay,
                selectedWeekdays: v.selectedWeekdays,
                importance: EventImportance(rawValue: v.importance) ?? .medium
            )
            event.mirrorKey = "wb:\(v.sourceID)"
            return event
        }
    }
}

// MARK: - 시험이 띄운 실행

/// **UI 시험이 띄운 실행인가** (`XCUIApplication.launchArguments` 에 `-uiTesting`).
///
/// UI 시험은 앱을 진짜로 띄워 할 일을 적는다. 표시가 없으면 그 줄이 **진짜 스토어**에 들어가고,
/// 그 스토어는 iCloud 로 맥 · 다른 아이폰과 이어져 있어 시험이 적은 'UI 시험 12345' 가
/// 사람의 할 일 목록에 선다 (2026-12, 실제로 그랬다).
///
/// 그래서 시험이 띄운 실행은 두 스토어를 **메모리 안에서만** 열고, 앱 밖으로 쓰는 길
/// (iCloud · 백업 금고 · 할 일 안전망 · 맥과 잇는 다리 · 위젯 · 공유 상자 · 사용 통계)을 닫는다.
/// 맥 앱의 같은 이름 파일과 같은 규칙이다 (→ macOS/WeekBlocks/LaunchEnvironment.swift).
enum LaunchEnvironment {
    static let isUITesting = ProcessInfo.processInfo.arguments.contains("-uiTesting")
}

// MARK: - 일정 조정 제안 (맥과 같은 셈 → Shared/TimeAdvisor.swift)

extension WeekBlocksStore {
    /// 오늘부터 이레 동안 옮기면 나은 블록들 — 겹친 것 · 꽉 찬 날의 것 · 흩어진 빈 시간(조각 모음) · 잘 못 끝내던 시간대의 것.
    /// 맥 '무지개 공방'의 일정 조정 제안과 **같은 계산**이다. 두 기기가 같은 주를 보고 다른 말을 하면 안 된다.
    ///
    /// 이레를 요일 열쇠(DayOfWeek)로 세므로 오늘부터 일곱 날은 요일이 겹치지 않는다 — 일요일 시작이든 월요일 시작이든
    /// 날짜로 열쇠를 찾으니(→ dayKey) 맥의 주 시작 설정과 상관없이 같은 블록에 닿는다.
    struct Advice {
        var proposals: [TimeAdvisor.Proposal] = []
        /// 요일 → 실제 날짜 (오늘부터 이레).
        var dates: [DayOfWeek: Date] = [:]
    }

    @MainActor
    func scheduleAdvice(now: Date = Date()) -> Advice {
        guard let container else { return Advice() }
        let cal = Calendar.current
        let today = cal.startOfDay(for: now)
        let dates = (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: today) }
        var byDay: [DayOfWeek: Date] = [:]
        for d in dates { byDay[DayOfWeek(rawValue: Self.dayKey(for: d).day) ?? .mon] = d }
        let openDays = dates.map { DayOfWeek(rawValue: Self.dayKey(for: $0).day) ?? .mon }
        let todayDay = openDays.first
        let parts = cal.dateComponents([.hour, .minute], from: now)
        let nowHour = Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60

        let context = ModelContext(container)
        let routineNames = Set(((try? context.fetch(FetchDescriptor<Routine>())) ?? []).map(\.name))
        let allBlocks = ((try? context.fetch(FetchDescriptor<PlanBlock>())) ?? []).filter(TodoSharing.isVisible)
        let calendarOn = ProEntitlement.allows(.calendarImport)
        let planned = calendarOn ? plannedCalendarCopies() : .init()

        var items: [TimeAdvisor.Item] = []
        var fixedBusy: [DayOfWeek: [(Double, Double)]] = [:]
        var softBusy: [DayOfWeek: [(Double, Double)]] = [:]
        for (date, day) in zip(dates, openDays) {
            let input = dayInput(for: date)
            let fixed = (calendarOn ? CalendarMirror.shared.timedEvents(on: date, planned: planned) : [])
                .enumerated()
                .map { i, e in
                    TimelineLayout.FixedEvent(id: "\(e.key)#\(i)", title: e.title, start: e.start, end: e.end,
                                              color: Color(cgColor: e.color))
                }
            // 블록은 빼고 그 하루의 뼈대만 — 루틴 · 끼니 · 캘린더. 블록끼리는 TimeAdvisor 가 따로 센다.
            let segs = TimelineLayout.segments(
                routines: input.fixedRoutines, blocks: [], quota: input.quotaRoutines,
                routineStartOverride: input.routineStartOverride,
                quotaPlacement: input.quotaPlacement, quotaHidden: input.quotaHidden,
                fixedEvents: fixed).segments
            fixedBusy[day] = segs.filter { !$0.isFlexible && ($0.kind == .routine || $0.kind == .calendarEvent) }
                .map { ($0.start, $0.end) }
            softBusy[day] = segs.filter { $0.isFlexible || $0.kind == .quota }.map { ($0.start, $0.end) }

            for b in input.blocks where !b.withinRoutine && !b.isAllDay && b.durationHours > 0 {
                items.append(TimeAdvisor.Item(
                    id: Self.adviceToken(b), title: b.title, day: day, startHour: b.startHour,
                    band: b.timeBand, duration: b.durationHours,
                    // 캘린더가 정한 것 · 이미 돌아본 것 · 루틴 이름의 줄 · 오늘 이미 시작한 것은 옮기자고 하지 않는다 (맥과 같은 규칙).
                    locked: b.calendarEventID != nil || b.reviewStatus != nil || routineNames.contains(b.title)
                        || (day == todayDay && b.startHour >= 0 && b.startHour < nowHour)))
            }
        }
        let history = allBlocks.filter { !routineNames.contains($0.title) }.compactMap { TimeAdvisor.Past($0) }
        let proposals = TimeAdvisor.proposals(items: items, fixedBusy: fixedBusy, softBusy: softBusy,
                                              openDays: openDays, today: todayDay.map { ($0, nowHour) },
                                              history: history)
        return Advice(proposals: proposals, dates: byDay)
    }

    /// **사람이 '옮기기'를 눌렀다** — 그 블록을 제안한 날 · 시각으로. 새로 만들지 않고 이미 있는 블록만 옮긴다.
    /// (위 '쓰지 않는다'는 앱이 스스로 약속을 적는 일을 막은 것이다. 이것은 사람이 하나하나 고른 것이다.)
    @MainActor
    @discardableResult
    func apply(_ proposals: [TimeAdvisor.Proposal], dates: [DayOfWeek: Date]) -> Bool {
        guard let context = container?.mainContext else { return false }
        let blocks = (try? context.fetch(FetchDescriptor<PlanBlock>())) ?? []
        var changed = false
        for p in proposals {
            guard let block = blocks.first(where: { Self.adviceToken($0) == p.id }),
                  let date = dates[p.toDay] else { continue }
            let key = Self.dayKey(for: date)
            block.dayRaw = key.day
            block.weekStartDate = key.weekStart
            block.startHour = p.toStart
            if p.toStart >= 0 { block.timeBand = .containing(p.toStart) }
            changed = true
        }
        guard changed else { return false }
        try? context.save()
        NotificationCenter.default.post(name: .weekBlocksPlanDidChange, object: nil)
        return true
    }

    private static func adviceToken(_ block: PlanBlock) -> String {
        "block:" + String(describing: block.persistentModelID)
    }
}
