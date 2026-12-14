//
//  ScheduleViewModel.swift
//  ScheduleDensityApp
//
//  Created by Claude on 2025-03-01.
//

import Foundation
import SwiftUI
import SwiftData
import CoreData  // NSPersistentStoreRemoteChange (CloudKit 원격 변경 알림)

// 기간 분석 정보
struct PeriodAnalysis {
    var maxOverlappingEvents: Int  // 최대 겹치는 일정 수
    var busiestDate: Date?          // 가장 바쁜 날짜
    var busiestDateEventCount: Int  // 가장 바쁜 날의 일정 수
    var totalDays: Int              // 총 기간 (일수)
    var averageEventsPerDay: Double // 평균 일정 수
    var maxHoursPerDay: Double      // 하루 최대 소요시간
    var busiestDateByHours: Date?   // 시간 기준 가장 바쁜 날
}

// 일정 통계 정보
struct EventStatistics {
    var totalEvents: Int = 0
    var activeEvents: Int = 0
    var completedEvents: Int = 0
    var infiniteEvents: Int = 0

    var highImportanceCount: Int = 0
    var mediumImportanceCount: Int = 0
    var lowImportanceCount: Int = 0

    var totalHours: Double = 0.0
    var averageHoursPerEvent: Double = 0.0
    var averageHoursPerDay: Double = 0.0

    var busiestDate: Date?
    var busiestDateHours: Double = 0.0
    var busiestDateEventCount: Int = 0

    var weekdayDistribution: [Int: Double] = [:]  // 요일별 주간 평균 일정 수
    var totalWeeks: Int = 0  // 전체 주 수
    var laneDistribution: [Int: Int] = [:]      // 레인별 일정 수

    var longestEvent: Event?
    var shortestEvent: Event?
}

// 주간 인사이트 정보
struct WeekInsights {
    var freestDay: DayInsight?      // 가장 한가한 날
    var busiestDay: DayInsight?     // 가장 바쁜 날
    var tomorrowInsight: DayInsight? // 내일 정보
    var todayInsight: DayInsight?    // 오늘 정보
}

// 일별 인사이트
/// 하루가 얼마나 찼는지 읽는 눈금.
///
/// 기준은 '꽉 찼는가'가 아니라 **'80% 선을 넘었는가'**다.
/// 큐잉 이론에서 가동률이 80%에서 90%로 오르면 대기 시간은 두 배가 되고, 100%에 닿으면
/// 사실상 무한대가 된다 (DeMarco, *Slack*). 아낀 시간을 매번 일로 채우면 가동률이
/// 100%로 수렴하고, 예상 못한 일 하나에 하루가 통째로 무너진다.
///
/// 그래서 이 눈금은 여유를 '아직 안 쓴 자리'가 아니라 '지켜야 하는 자리'로 읽는다.
enum LoadLevel {
    case easy, normal, tight, over

    /// 이 위로는 여유가 사라진다. 추천기도 같은 선을 쓴다 (→ recommendScheduleSlots).
    static let tightThreshold = 0.8

    init(rate: Double) {
        if rate >= 1.0 { self = .over }
        else if rate >= Self.tightThreshold { self = .tight }
        else if rate >= 0.5 { self = .normal }
        else { self = .easy }
    }

    var emoji: String {
        switch self {
        case .easy:   return "😌"
        case .normal: return "📅"
        case .tight:  return "🔥"
        case .over:   return "🚨"
        }
    }

    var text: String {
        switch self {
        case .easy:   return String(localized: "여유 있어요")
        case .normal: return String(localized: "보통이에요")
        case .tight:  return String(localized: "빠듯해요")
        case .over:   return String(localized: "넘쳤어요")
        }
    }
}

struct DayInsight {
    var date: Date
    var totalHours: Double
    var eventCount: Int
    /// 점유율의 분모 — 잘 시간을 뺀 하루. 24시간이 아니다.
    ///
    /// 예전에는 24로 나눴다. 그러면 6시간이 잡힌 하루가 25%가 되어 "한가해요"로 읽혔는데,
    /// 실제로 쓸 수 있는 17시간 기준으로는 35%다. 같은 파일의 `analyzeFreeTime`은
    /// 이미 잘 시간을 빼고 있었으므로, 두 군데가 서로 다른 분모를 쓰고 있었다.
    var capacityHours: Double
    /// 0.0 ~ (1.0을 넘을 수 있다). 넘친 상태를 눌러 숨기지 않는다 —
    /// 화면에서 막대를 그릴 때만 1.0으로 자른다.
    var occupancyRate: Double

    var level: LoadLevel { LoadLevel(rate: occupancyRate) }
    var statusEmoji: String { level.emoji }
    var statusText: String { level.text }

    /// 아직 아무것도 안 잡힌 시간. 메울 구멍이 아니라 지킬 자산이다.
    var slackHours: Double { max(0, capacityHours - totalHours) }
}

/// 일정을 못 지운 이유. 사람이 읽을 말은 화면이 아니라 여기서 낸다.
enum EventDeletionError: LocalizedError {
    case noStore
    case cloudUnreachable

    var errorDescription: String? {
        switch self {
        case .noStore:          return String(localized: "저장소를 열지 못했습니다.")
        case .cloudUnreachable: return String(localized: "iCloud 에 닿지 못했습니다.")
        }
    }
}

@Observable
class ScheduleViewModel {
    var showingAddEvent = false
    var eventToEdit: Event? = nil  // 수정할 일정 (nil이면 수정 모드 아님)
    var lastAddedEventDate: Date? = nil  // 마지막 추가된 일정의 시작일
    var currentWeekStart: Date = Date().startOfWeek
    var dataRefreshTrigger = UUID()

    // 이벤트별 레인 할당 정보 저장
    // ⚠️ 아래 셋과 캐시들은 지켜보지 않는다(@ObservationIgnored). 무지개 격자를 **그리는 도중**
    //    assignLanesToEvents · fetchEvents 가 이 값을 고치는데, 지켜보는 값이면 SwiftUI 가
    //    그리는 중에 바뀌었다며 앱을 멈춘다(AttributeGraph precondition, 2026-12-14).
    //    같은 그리기에서 고친 뒤에 읽으므로 지켜보지 않아도 늘 새 값이다.
    @ObservationIgnored var eventLaneAssignments: [String: Int] = [:]  // Event.laneKey를 key로 사용

    // 레인 내 이벤트 인덱스 정보 (색상 변형용)
    @ObservationIgnored var eventIndexInLane: [String: Int] = [:]  // Event.laneKey -> 레인 내 인덱스 (0부터 시작)
    @ObservationIgnored var laneEventCounts: [Int: Int] = [:]      // lane -> 총 이벤트 수

    // 현재 로드된 날짜 범위 추적
    var currentStartDate: Date
    var currentEndDate: Date

    // 설정: 표시할 개월 수 (오늘 ± N개월)
    var monthsToShow: Int

    // 설정: 평균 수면시간 (시간 단위)
    var sleepHoursPerDay: Double

    // 설정: 지나간 이벤트 표시 여부
    var showPastEvents: Bool

    // 설정: Mac '무지개 공방(WeekBlocks)' 계획을 밀도에 합쳐 표시할지 (읽기 전용)
    var showWeekBlocksPlans: Bool

    // 설정: 종료일까지 이어서 칠할지.
    // 주 1회 연습이라도 두 달 뒤 공연이면 그 두 달은 이 일에 매여 있는 시간이다.
    // 켜면 기간 전체를 옅게 깔고, 실제로 하는 날만 진하게 남긴다. (기본 켜짐)
    var fillSpanToEndDate: Bool

    // WeekBlocks(macOS) 계획을 같은 iCloud에서 읽어 시각화용 Event로 변환하는 스토어.
    // 할 일 탭에서 '오늘로 배정'할 때도 같은 인스턴스에 쓴다(컨테이너 중복 생성 금지).
    private let weekBlocksStore = WeekBlocksStore.shared
    // 매 fetchEvents 호출마다 CloudKit 스토어를 다시 읽지 않도록 dataRefreshTrigger 기준 캐시.
    @ObservationIgnored private var weekBlocksCache: [Event] = []
    @ObservationIgnored private var weekBlocksCacheToken: UUID? = nil
    /// 기간 없는 할 일 묶음(→ TodoRainbowBundle). 새로 고침 신호와 **날짜**로 캐시한다 —
    /// 자정을 넘기면 어제 칸에 서 있던 묶음이 오늘로 옮겨 가야 한다.
    @ObservationIgnored private var todoBundleCache: [Event] = []
    @ObservationIgnored private var todoBundleCacheKey: (token: UUID, day: Date)? = nil
    @ObservationIgnored private var todoSaveObserver: NSObjectProtocol?
    /// 캘린더 미러(→ CalendarMirror). 새로 고침 신호로 캐시한다.
    @ObservationIgnored private var calendarCache: [Event] = []
    @ObservationIgnored private var calendarCacheToken: UUID? = nil
    @ObservationIgnored private var calendarObserver: NSObjectProtocol?
    // CloudKit 원격 변경(첫 동기화·다른 기기 변경) 시 화면을 갱신하기 위한 옵저버.
    @ObservationIgnored private var remoteChangeObserver: NSObjectProtocol?
    // 앱 안에서 '오늘로 배정'해 계획이 바뀐 경우의 옵저버.
    @ObservationIgnored private var planChangeObserver: NSObjectProtocol?
    // 원격 변경 알림 디바운스 — 앱 내 4개 스토어의 저장·동기화 이벤트마다 알림이 오므로
    // 몰아서 한 번만 갱신한다 (없으면 124일치 밀도 재계산이 초 단위로 반복됨).
    @ObservationIgnored private var remoteChangeDebounce: DispatchWorkItem?

    // 레인별 색상 (무지개 순서)
    /// 위젯도 같은 색을 써야 해서 팔레트는 공유 파일에 둔다 (→ ColorHex.swift).
    static let laneColors = RainbowPalette.laneColors

    var modelContext: ModelContext?

    init() {
        currentWeekStart = Date().startOfWeek

        // 날짜 범위 먼저 초기화
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        currentStartDate = today
        currentEndDate = today

        // 설정 로드 (기본값: 2개월)
        let savedMonths = UserDefaults.standard.integer(forKey: "monthsToShow")
        monthsToShow = savedMonths > 0 ? savedMonths : 2

        // 수면시간 로드 (기본값: 7시간)
        let savedSleep = UserDefaults.standard.double(forKey: "sleepHoursPerDay")
        sleepHoursPerDay = savedSleep > 0 ? savedSleep : 7.0

        // 지나간 이벤트 표시 로드 (기본값: false - 숨김)
        showPastEvents = UserDefaults.standard.bool(forKey: "showPastEvents")

        // WeekBlocks 계획 표시 로드 (기본값: true - 켜짐). 키가 없으면 true.
        if UserDefaults.standard.object(forKey: "showWeekBlocksPlans") == nil {
            showWeekBlocksPlans = true
        } else {
            showWeekBlocksPlans = UserDefaults.standard.bool(forKey: "showWeekBlocksPlans")
        }

        // 종료일까지 이어 칠하기 로드 (기본값: true - 켜짐). 키가 없으면 true.
        if UserDefaults.standard.object(forKey: "fillSpanToEndDate") == nil {
            fillSpanToEndDate = true
        } else {
            fillSpanToEndDate = UserDefaults.standard.bool(forKey: "fillSpanToEndDate")
        }

        // 설정에 따라 날짜 범위 업데이트
        updateDateRange()

        // Clean up old exceptions on launch
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.cleanupOldExceptions()
        }

        // CloudKit이 WeekBlocks 데이터를 내려받으면(첫 동기화·원격 변경) 캐시를 비우고 화면 갱신.
        remoteChangeObserver = NotificationCenter.default.addObserver(
            forName: .NSPersistentStoreRemoteChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            // 연속으로 쏟아지는 알림을 1.5초로 묶어 한 번만 갱신
            self.remoteChangeDebounce?.cancel()
            let work = DispatchWorkItem { [weak self] in
                guard let self else { return }
                self.weekBlocksCacheToken = nil
                self.dataRefreshTrigger = UUID()
                AppLog.schedule.debug("🔄 [WeekBlocks] 원격 변경 감지 → 데이터 갱신")
            }
            self.remoteChangeDebounce = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5, execute: work)
        }

        // 비추는 캘린더를 바꿨거나 캘린더 쪽 일정이 바뀌었다.
        calendarObserver = NotificationCenter.default.addObserver(
            forName: .calendarMirrorDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            self.calendarCacheToken = nil
            self.dataRefreshTrigger = UUID()
        }

        // 할 일을 적거나 끝내면 오늘 칸의 묶음 개수가 바뀐다. 할 일 스토어는 이 뷰모델이
        // 안 보는 컨테이너라, 거기서 저장이 일어났다는 것만 듣고 다시 센다.
        todoSaveObserver = NotificationCenter.default.addObserver(
            forName: ModelContext.didSave,
            object: nil,
            queue: .main
        ) { [weak self] note in
            guard let self,
                  let context = note.object as? ModelContext,
                  let todos = WeekBlocksStore.sharedContainer,
                  context.container === todos else { return }
            self.todoBundleCacheKey = nil
            self.dataRefreshTrigger = UUID()
        }

        // 할 일 탭에서 '오늘로 배정'한 경우. 같은 프로세스의 로컬 저장이라
        // NSPersistentStoreRemoteChange가 오지 않으므로 즉시(디바운스 없이) 갱신한다.
        planChangeObserver = NotificationCenter.default.addObserver(
            forName: .weekBlocksPlanDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            self.weekBlocksCacheToken = nil
            self.dataRefreshTrigger = UUID()
            AppLog.schedule.debug("🔄 [WeekBlocks] 계획 변경(앱 내) → 데이터 갱신")
        }
    }

    deinit {
        if let remoteChangeObserver {
            NotificationCenter.default.removeObserver(remoteChangeObserver)
        }
        if let planChangeObserver {
            NotificationCenter.default.removeObserver(planChangeObserver)
        }
        if let todoSaveObserver {
            NotificationCenter.default.removeObserver(todoSaveObserver)
        }
        if let calendarObserver {
            NotificationCenter.default.removeObserver(calendarObserver)
        }
    }

    // 날짜 범위 업데이트
    func updateDateRange() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        currentStartDate = calendar.date(byAdding: .month, value: -monthsToShow, to: today) ?? today
        currentEndDate = calendar.date(byAdding: .month, value: monthsToShow, to: today) ?? today

        AppLog.schedule.debug("📅 [ViewModel] 날짜 범위 업데이트: ±\(self.monthsToShow)개월 (\(self.currentStartDate) ~ \(self.currentEndDate))")
    }

    // 설정 업데이트
    func updateMonthsToShow(_ months: Int) {
        monthsToShow = months
        UserDefaults.standard.set(monthsToShow, forKey: "monthsToShow")
        updateDateRange()
        dataRefreshTrigger = UUID()
    }

    func updateSleepHours(_ hours: Double) {
        sleepHoursPerDay = hours
        UserDefaults.standard.set(sleepHoursPerDay, forKey: "sleepHoursPerDay")
    }

    func updateShowPastEvents(_ show: Bool) {
        showPastEvents = show
        UserDefaults.standard.set(showPastEvents, forKey: "showPastEvents")
        dataRefreshTrigger = UUID()
    }

    func updateShowWeekBlocksPlans(_ show: Bool) {
        showWeekBlocksPlans = show
        UserDefaults.standard.set(showWeekBlocksPlans, forKey: "showWeekBlocksPlans")
        dataRefreshTrigger = UUID()
    }

    func updateFillSpanToEndDate(_ fill: Bool) {
        fillSpanToEndDate = fill
        UserDefaults.standard.set(fillSpanToEndDate, forKey: "fillSpanToEndDate")
        dataRefreshTrigger = UUID()
    }

    /// Mac WeekBlocks 계획 → 시각화용 Event(메모리 전용). dataRefreshTrigger 기준 캐시.
    /// **무지개에 서 있는 맥 계획들.** 이미 구워 둔 캐시를 그대로 준다 —
    /// 하루 화면이 색을 맞추려고 `Event` 테이블을 다시 읽지 않도록 (→ DayTimelineView).
    func mirrorEvents() -> [Event] { weekBlocksEvents() }

    private func weekBlocksEvents() -> [Event] {
        guard showWeekBlocksPlans else { return [] }
        if weekBlocksCacheToken == dataRefreshTrigger { return weekBlocksCache }
        weekBlocksCache = weekBlocksStore.loadVisualEvents(rangeStart: currentStartDate, rangeEnd: currentEndDate)
        weekBlocksCacheToken = dataRefreshTrigger
        return weekBlocksCache
    }

    /// 무지개에 서 있는 캘린더 줄들. 하루 화면이 같은 줄 색을 찾는다 (→ DayTimelineView).
    func calendarMirrorEvents() -> [Event] { calendarEvents() }

    /// 고른 캘린더의 일정(→ CalendarMirror). 캘린더는 Pro다 — '가져오기'와 같은 잠금.
    /// ⚠️ 잠기면 **비추기도 멈춘다.** 켜 둔 채 구독이 끝났다고 계속 보이면 잠금이 이름뿐이다.
    private func calendarEvents() -> [Event] {
        guard ProEntitlement.allows(.calendarImport) else { return [] }
        if calendarCacheToken == dataRefreshTrigger { return calendarCache }
        // 맥이 이미 계획표에 옮겨 적은 회의는 맥 계획으로 서 있다. 두 번 세지 않는다.
        calendarCache = CalendarMirror.shared.visualEvents(from: currentStartDate, to: currentEndDate,
                                                           planned: weekBlocksStore.plannedCalendarCopies())
        calendarCacheToken = dataRefreshTrigger
        return calendarCache
    }

    /// 오늘 칸에 묶어 세우는 기간 없는 할 일 (→ TodoRainbowBundle).
    /// 이미 제 줄이 있는 할 일(`todoToken`)은 빼고 센다.
    private func todoBundleEvents(ownEvents: [Event]) -> [Event] {
        let today = Calendar.current.startOfDay(for: Date())
        if let key = todoBundleCacheKey, key.token == dataRefreshTrigger, key.day == today {
            return todoBundleCache
        }
        let linked = Set(ownEvents.compactMap(\.todoToken))
        let hours = weekBlocksStore.undatedOpenTodoHours(excluding: linked)
        todoBundleCache = TodoRainbowBundle.events(hours: hours, on: today)
        todoBundleCacheKey = (dataRefreshTrigger, today)
        return todoBundleCache
    }

    func setModelContext(_ context: ModelContext) {
        self.modelContext = context
        AppLog.schedule.debug("📌 [ViewModel] ModelContext 설정됨")
    }

    // MARK: - Week Navigation

    func moveToNextWeek() {
        currentWeekStart = Calendar.current.date(byAdding: .day, value: 7, to: currentWeekStart) ?? currentWeekStart
    }

    func moveToPreviousWeek() {
        currentWeekStart = Calendar.current.date(byAdding: .day, value: -7, to: currentWeekStart) ?? currentWeekStart
    }

    func moveToToday() {
        currentWeekStart = Date().startOfWeek
    }

    var weekDays: [Date] {
        let calendar = Calendar.current
        return (0..<7).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: currentWeekStart)
        }
    }

    var weekDescription: String {
        let calendar = Calendar.current
        guard let weekEnd = calendar.date(byAdding: .day, value: 6, to: currentWeekStart) else {
            return ""
        }

        // ⚠️ 로케일을 못 박지 않는다. 예전에 ko_KR 로 고정돼 있어서 영어로 쓰는 분에게도
        //    "9월 3일"이 나왔다. 형식은 템플릿(MMMd)으로만 말하고, 실제 글자 순서와
        //    낱말은 기기 언어가 정하게 둔다.

        return "\(currentWeekStart.formatted(template: "MMMd")) - \(weekEnd.formatted(template: "MMMd"))"
    }
    
    // MARK: - Event Management

    // 증분 동기화: CloudKit에 개별 이벤트 저장 (즉시 실행)
    private func syncEventToCloudKit(_ event: Event) {
        // ⚠️ 옛 수동 iCloud 일정 DB는 쉰다 — 맥·다른 폰과는 RainbowEvent로 오간다 (→ LegacyEventCloud).
        guard !LegacyEventCloud.isRetired else { return }

        // 동기화가 비활성화되어 있으면 CloudKit 저장 안함
        guard SyncSettingsManager.shared.isSyncEnabled else {
            AppLog.schedule.notice("⏭️ [ViewModel] Sync disabled, skipping CloudKit save")
            return
        }

        // iCloud 사용 불가능하면 CloudKit 저장 안함
        guard CloudKitManager.shared.isAvailable else {
            AppLog.schedule.notice("⏭️ [ViewModel] iCloud not available, skipping CloudKit save")
            return
        }

        AppLog.schedule.debug("🔄 [ViewModel] Syncing event to CloudKit: \"\(event.title)\"")

        CloudKitManager.shared.saveEvent(event) { [weak self] result in
            DispatchQueue.main.async {
                switch result {
                case .success(let recordName):
                    AppLog.schedule.notice("✅ [ViewModel] Event synced to CloudKit: \(recordName)")

                    // recordName을 Event에 저장
                    event.cloudKitRecordName = recordName

                    // SwiftData에 다시 저장
                    guard let context = self?.modelContext else { return }
                    do {
                        try context.save()
                        AppLog.schedule.notice("✅ [ViewModel] CloudKit recordName saved to local Event")
                    } catch {
                        AppLog.schedule.error("❌ [ViewModel] Failed to save recordName: \(String(describing: error), privacy: .public)")
                    }

                case .failure(let error):
                    AppLog.schedule.error("❌ [ViewModel] CloudKit sync failed: \(error.localizedDescription, privacy: .public)")
                }
            }
        }
    }

    func addEvent(_ event: Event) {
        guard let context = modelContext else {
            AppLog.schedule.warning("⚠️ [ViewModel] addEvent 실패: modelContext가 nil")
            return
        }
        context.insert(event)
        do {
            try context.save()
            AppLog.schedule.notice("✅ [ViewModel] 이벤트 추가됨: \"\(event.title)\" (\(event.startDate) ~ \(event.endDate))")

            // 마지막 추가된 일정의 시작일 저장 (스크롤 용도)
            lastAddedEventDate = event.startDate
            RainbowFunnel.reach(.firstEvent)

            // 증분 동기화: CloudKit에 개별 저장
            syncEventToCloudKit(event)
        } catch {
            AppLog.schedule.error("❌ [ViewModel] 이벤트 저장 실패: \(String(describing: error), privacy: .public)")
        }
    }

    /// 지금 이 일정을 지우면 무슨 일이 벌어지는가. 확인 문구가 이 값으로 갈린다
    /// (→ EventDeletion.swift).
    func deletionPlan(for event: Event) -> EventDeletion {
        guard event.cloudKitRecordName != nil else { return .localOnly }
        guard SyncSettingsManager.shared.isSyncEnabled else { return .syncOff }
        guard CloudKitManager.shared.isAvailable else {
            // 켠 직후에는 계정 확인이 아직 안 끝나 여기로 떨어질 수 있다.
            // 다시 물어 두면 사람이 한 번 더 눌렀을 때는 통과한다.
            CloudKitManager.shared.checkAccountStatus()
            return .unreachable
        }
        return .bothSides
    }

    /// 여러 개를 한꺼번에 지울 때의 계획. **하나라도 못 지우면 전부 막는다** —
    /// 절반만 지워지면 무엇이 남았는지 아무도 모른다.
    func deletionPlan(for events: [Event]) -> EventDeletion {
        if events.contains(where: { deletionPlan(for: $0).isAllowed == false }) { return .unreachable }
        if !SyncSettingsManager.shared.isSyncEnabled { return .syncOff }
        return events.contains { $0.cloudKitRecordName != nil } ? .bothSides : .localOnly
    }

    /// 일정을 지운다. **iCloud 것을 먼저 지우고, 그게 끝난 뒤에 이 기기 것을 지운다.**
    ///
    /// 순서가 이 함수의 전부다. 로컬을 먼저 지우면 저쪽 삭제가 실패했을 때 무엇을
    /// 지우려 했는지조차 안 남고(recordName 이 그 줄과 함께 사라진다), 그 레코드는
    /// 다음 동기화 때 조용히 되돌아온다. 지웠는데 다시 나타나는 것은 삭제가 아니다.
    @discardableResult
    func deleteEvent(_ event: Event) async -> Result<Void, Error> {
        guard let context = modelContext else {
            AppLog.schedule.warning("⚠️ [ViewModel] deleteEvent 실패: modelContext가 nil")
            return .failure(EventDeletionError.noStore)
        }

        let plan = deletionPlan(for: event)
        guard plan.isAllowed else {
            AppLog.schedule.error("⛔️ [ViewModel] iCloud 에 닿지 못해 삭제를 멈춘다: \"\(event.title)\"")
            return .failure(EventDeletionError.cloudUnreachable)
        }

        if case .bothSides = plan, let recordName = event.cloudKitRecordName {
            do {
                try await CloudKitManager.shared.deleteEvent(recordName: recordName)
            } catch {
                AppLog.schedule.error("❌ [ViewModel] CloudKit 삭제 실패, 로컬도 두고 멈춘다: \(error.localizedDescription, privacy: .public)")
                return .failure(error)
            }
        }

        // 맥과 함께 쓰는 사본에도 '지움' 표를 찍게 미리 알린다 (→ RainbowBridge).
        await RainbowBridge.shared.willDelete([event])
        context.delete(event)
        do {
            try context.save()
            AppLog.schedule.notice("🗑️ [ViewModel] 이벤트 삭제됨: \"\(event.title)\"")
        } catch {
            AppLog.schedule.error("❌ [ViewModel] 이벤트 삭제 실패: \(String(describing: error), privacy: .public)")
            return .failure(error)
        }
        dataRefreshTrigger = UUID()
        return .success(())
    }

    func updateEvent(_ event: Event) {
        guard let context = modelContext else {
            AppLog.schedule.warning("⚠️ [ViewModel] updateEvent 실패: modelContext가 nil")
            return
        }
        do {
            try context.save()
            AppLog.schedule.debug("🔄 [ViewModel] 이벤트 업데이트됨: \"\(event.title)\"")

            // 증분 동기화: CloudKit에 개별 업데이트
            syncEventToCloudKit(event)
        } catch {
            AppLog.schedule.error("❌ [ViewModel] 이벤트 업데이트 실패: \(String(describing: error), privacy: .public)")
        }
    }

    func fetchEvents() -> [Event] {
        guard let context = modelContext else {
            AppLog.schedule.warning("⚠️ [ViewModel] fetchEvents 실패: modelContext가 nil")
            return []
        }

        let descriptor = FetchDescriptor<Event>(
            sortBy: [SortDescriptor(\.startDate)]
        )

        do {
            let ownEvents = try context.fetch(descriptor)
            // Mac WeekBlocks 계획(읽기 전용·메모리). 같은 밀도 파이프라인에 투입하되,
            // '지나간 이벤트' 필터는 적용하지 않는다 — 아래 주석 참조.
            // 장기 플랜의 회차를 맥이 블록으로 옮겨 적은 것은 빼고 센다 — 같은 회차가 두 칸이 되지 않게.
            // 회차는 장기 플랜 줄에 진하게 서 있다 (→ Event.carriesSession).
            let sessionPlans = ownEvents.filter { $0.sessionsData != nil }
            let weekBlocks = sessionPlans.isEmpty ? weekBlocksEvents() : weekBlocksEvents().filter { m in
                !sessionPlans.contains { $0.carriesSession(blockTitle: m.title, on: m.startDate) }
            }
            // 기간 없는 할 일은 오늘 칸에 묶어서 선다. 오늘뿐이라 지나간 필터와 상관없다.
            let todoBundles = todoBundleEvents(ownEvents: ownEvents)
            // 캘린더 미러도 맥 계획처럼 지나간 필터에서 면제한다 — 캘린더에 있는 그대로 보인다.
            let calendarMirror = calendarEvents()

            // 지나간 이벤트 필터링.
            //
            // ⚠️ 이 필터는 **사용자가 이 앱에서 관리하는 일정에만** 적용한다.
            //    WeekBlocks 계획은 맥 화면을 그대로 비추는 읽기 전용 미러다. 그런데 루틴은
            //    endDate가 미래(referenceDate+N주)라 필터를 통과하는 반면, 계획 블록은
            //    startDate==endDate인 하루짜리라 지난 날짜면 전부 걸러진다.
            //    그 결과 같은 과거 날짜에 루틴만 남고 계획만 사라져 맥 화면과 어긋났다.
            //    미러 데이터는 필터에서 면제해 맥과 동일하게 보이도록 한다.
            if !showPastEvents {
                let calendar = Calendar.current
                let today = calendar.startOfDay(for: Date())

                let activeOwnEvents = ownEvents.filter { event in
                    // 무한 반복 이벤트는 항상 표시
                    if event.isInfinite {
                        return true
                    }
                    // 종료일이 오늘 이후인 이벤트만 표시
                    return event.effectiveEndDate() >= today
                }

                AppLog.schedule.debug("📊 [ViewModel] 이벤트 조회됨: 내 일정 \(ownEvents.count)개 중 활성 \(activeOwnEvents.count)개 + WB 미러 \(weekBlocks.count)개(필터 면제) + 할 일 묶음 \(todoBundles.count)줄 + 캘린더 \(calendarMirror.count)줄")
                return activeOwnEvents + weekBlocks + todoBundles + calendarMirror
            } else {
                let allEvents = ownEvents + weekBlocks + todoBundles + calendarMirror
                AppLog.schedule.debug("📊 [ViewModel] 이벤트 조회됨: \(allEvents.count)개 (지나간 이벤트·WB 포함)")
                return allEvents
            }
        } catch {
            AppLog.schedule.error("❌ [ViewModel] 이벤트 조회 실패: \(String(describing: error), privacy: .public)")
            return []
        }
    }

    // MARK: - Exception Cleanup

    func cleanupOldExceptions() {
        let events = fetchEvents()
        var cleanedCount = 0

        for event in events {
            let beforeCount = event.excludedDates.count
            event.cleanupOldExceptions()
            let afterCount = event.excludedDates.count

            if beforeCount != afterCount {
                cleanedCount += (beforeCount - afterCount)
                updateEvent(event)
            }
        }

        if cleanedCount > 0 {
            AppLog.schedule.notice("🧹 [ViewModel] 30일 지난 예외 \(cleanedCount)개 정리 완료")
        }
    }

    // MARK: - Period Analysis

    func analyzePeriod(startDate: Date, endDate: Date) -> PeriodAnalysis {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: startDate)
        let end = calendar.startOfDay(for: endDate)

        // 기간 내 일수 계산
        let totalDays = calendar.dateComponents([.day], from: start, to: end).day ?? 0 + 1

        // 기존 일정 가져오기
        let allEvents = fetchEvents()

        var maxOverlapping = 0
        var busiestDate: Date? = nil
        var busiestDateCount = 0
        var totalEventDays = 0
        var maxHours = 0.0
        var busiestDateByHours: Date? = nil

        // 날짜별로 순회하며 분석
        var currentDate = start
        while currentDate <= end {
            // 해당 날짜에 진행 중인 일정들 찾기
            let eventsOnDate = allEvents.filter { $0.occursOn(date: currentDate) }
            let eventCount = eventsOnDate.count

            // 해당 날짜의 총 소요시간 계산
            let totalHours = eventsOnDate.reduce(0.0) { $0 + $1.hoursPerDay }

            if eventCount > 0 {
                totalEventDays += 1
            }

            // 최대 겹치는 일정 수 업데이트 (개수 기준)
            if eventCount > busiestDateCount {
                busiestDateCount = eventCount
                busiestDate = currentDate
            }

            // 최대 소요시간 업데이트 (시간 기준)
            if totalHours > maxHours {
                maxHours = totalHours
                busiestDateByHours = currentDate
            }

            maxOverlapping = max(maxOverlapping, eventCount)

            // 다음 날로 이동
            guard let nextDate = calendar.date(byAdding: .day, value: 1, to: currentDate) else { break }
            currentDate = nextDate
        }

        let averageEvents = totalDays > 0 ? Double(totalEventDays) / Double(totalDays) : 0.0

        return PeriodAnalysis(
            maxOverlappingEvents: maxOverlapping,
            busiestDate: busiestDate,
            busiestDateEventCount: busiestDateCount,
            totalDays: totalDays,
            averageEventsPerDay: averageEvents,
            maxHoursPerDay: maxHours,
            busiestDateByHours: busiestDateByHours
        )
    }

    // MARK: - Density Calculation

    // MARK: - 무지개 계산 보관
    //
    // 무지개는 이제 탭이 아니라 여닫는 시트라, 열 때마다 화면이 새로 서고 넉 달치 밀도와
    // 레인 배치를 처음부터 다시 셌다 — 그동안 '로딩 중'이 떴다 (사용자 의견, 2026-12-14).
    // 일정이 그대로면 답도 그대로다. **일정 지문**이 같으면 지난 답을 돌려준다.
    // 무엇이 바뀌었든(앱 안 · 맥 · 캘린더 · 설정 · 날짜) 지문에 닿으므로 따로 지우는 곳이 없다.

    /// 마지막으로 센 밀도. 시트가 새로 설 때 이것부터 그려 '로딩 중' 없이 연다.
    /// 그사이 지워진 일정이 섞여 있으면 비운 것을 돌려준다 — 지운 일정을 그리면 죽는다.
    var cachedDensityData: [DayDensity] {
        let fresh = densityCacheStore.allSatisfy { day in (day.events + day.spanEvents).allSatisfy { !$0.isDeleted } }
        return fresh ? densityCacheStore : []
    }
    @ObservationIgnored private var densityCacheStore: [DayDensity] = []
    @ObservationIgnored private var densityCacheKey: Int?
    @ObservationIgnored private var laneCache: (key: Int, events: [Event])?

    /// 무지개 답을 가르는 모든 것의 지문 — 일정의 내용, 보는 기간, 설정, 오늘 날짜.
    private func rainbowSignature(of events: [Event]) -> Int {
        var h = Hasher()
        h.combine(currentStartDate)
        h.combine(currentEndDate)
        h.combine(showPastEvents)
        h.combine(fillSpanToEndDate)
        h.combine(showWeekBlocksPlans)
        h.combine(sleepHoursPerDay)
        h.combine(Calendar.current.startOfDay(for: Date()))
        h.combine(events.count)
        for e in events {
            h.combine(e.laneKey)
            h.combine(e.title)
            h.combine(e.startDate)
            h.combine(e.endDate)
            h.combine(e.color)
            h.combine(e.hoursPerDay)
            h.combine(e.selectedWeekdays)
            h.combine(e.weeklyPatternData)
            h.combine(e.repeatWeeks)
            h.combine(e.sessionsData)
            h.combine(e.importanceRaw)
            h.combine(e.isInfinite)
            h.combine(e.excludedDatesData)
            h.combine(e.todoToken)
        }
        return h.finalize()
    }

    /// 앱이 켜진 뒤 한가할 때 미리 세어 둔다 — 처음 여는 무지개도 곧바로 선다.
    func prewarmRainbow() {
        _ = getAllDensityData()
        _ = assignLanesToEvents()
    }

    func getAllDensityData() -> [DayDensity] {
        AppLog.schedule.debug("🔄 [ViewModel] getAllDensityData 호출됨")
        // 무지개 탭을 열 때마다 도는 가장 무거운 계산 — 조회와 밀도 계산을 따로 잰다.
        let events = AppLog.measure("FetchEvents") { fetchEvents() }
        let key = rainbowSignature(of: events)
        if key == densityCacheKey {
            AppLog.schedule.debug("♻️ [ViewModel] 일정이 그대로라 지난 밀도를 쓴다")
            return densityCacheStore
        }

        // 이벤트가 없어도 날짜 범위는 생성
        let densities = AppLog.measure("DensityCalculation") {
            DensityCalculator.calculateRangeDensity(
                from: currentStartDate,
                to: currentEndDate,
                events: events
            )
        }
        AppLog.schedule.debug("📈 [ViewModel] 밀도 데이터 계산 완료: \(densities.count)일치 (이벤트 \(events.count)개)")
        densityCacheStore = densities
        densityCacheKey = key
        return densities
    }

    // 주간 인사이트 계산 (오늘부터 7일간)
    func getWeekInsights() -> WeekInsights {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let weekEnd = calendar.date(byAdding: .day, value: 6, to: today) else {
            return WeekInsights()
        }

        let events = fetchEvents()
        let densities = DensityCalculator.calculateRangeDensity(
            from: today,
            to: weekEnd,
            events: events
        )

        // 각 날짜별 인사이트 생성
        let dayInsights: [DayInsight] = densities.map { density in
            // 해당 날짜의 총 시간 계산
            let totalHours = density.events.reduce(0.0) { $0 + $1.hoursPerDay }
            // 점유율의 분모는 잘 시간을 뺀 하루다 (→ DayInsight.capacityHours).
            let capacity = max(1.0, 24.0 - sleepHoursPerDay)

            return DayInsight(
                date: density.date,
                totalHours: totalHours,
                eventCount: density.events.count,
                capacityHours: capacity,
                occupancyRate: totalHours / capacity
            )
        }

        guard !dayInsights.isEmpty else {
            return WeekInsights()
        }

        // 가장 한가한 날 (occupancyRate가 가장 낮은 날)
        let freestDay = dayInsights.min(by: { $0.occupancyRate < $1.occupancyRate })

        // 가장 바쁜 날 (occupancyRate가 가장 높은 날)
        let busiestDay = dayInsights.max(by: { $0.occupancyRate < $1.occupancyRate })

        // 오늘
        let todayInsight = dayInsights.first

        // 내일
        let tomorrowInsight = dayInsights.count > 1 ? dayInsights[1] : nil

        return WeekInsights(
            freestDay: freestDay,
            busiestDay: busiestDay,
            tomorrowInsight: tomorrowInsight,
            todayInsight: todayInsight
        )
    }

    // 주간 밀도 데이터 (오늘부터 7일간)
    func weekDensity() -> [DayDensity] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let weekEnd = calendar.date(byAdding: .day, value: 6, to: today) else {
            return []
        }

        let events = fetchEvents()
        return DensityCalculator.calculateRangeDensity(
            from: today,
            to: weekEnd,
            events: events
        )
    }

    func getEventsForDate(_ date: Date) -> [Event] {
        let events = fetchEvents()
        return events.filter { $0.occursOn(date: date) }
            .sorted { $0.startDate < $1.startDate }
    }

    // 레인별 최대 칸 채우기 알고리즘 (Lane Packing)
    // 목표: 1번 레인에 최대한 많은 칸 채우기 → 2번 레인 → 3번 레인...
    // 각 레인마다 겹치지 않는 일정을 최대한 많이 배치
    // 레인별 점수 계산 (1번 레인: 10,000,000점, 2번: 1,000,000점, ...)
    private func pointsPerCell(for lane: Int) -> Int {
        let exponent = 7 - lane  // 1번 레인(0): 7, 2번(1): 6, ..., 7번(6): 1
        return Int(pow(10.0, Double(exponent)))
    }

    func assignLanesToEvents() -> [Event] {
        let events = fetchEvents()

        guard !events.isEmpty else { return [] }

        // 일정이 그대로면 배치도 그대로다 — 레인 배정 표(eventLaneAssignments 등)도 그때 것이 남아 있다.
        let key = rainbowSignature(of: events)
        if let laneCache, laneCache.key == key { return laneCache.events }
        let placed = packLanes(events)
        laneCache = (key, placed)
        return placed
    }

    private func packLanes(_ events: [Event]) -> [Event] {

        laneLog("\n" + String(repeating: "=", count: 60))
        laneLog("📌 [Lane Packing] 시작 - 총 \(events.count)개 일정")
        laneLog("   목표: 1번 레인에 최대한 많은 칸 배치 (점수 최대화)")
        laneLog("   전략: ① 긴 일정 우선 배치 ② 백트래킹으로 최적 조합 탐색")
        laneLog("         ③ Gap Filling으로 빈 구간 메우기 ④ 압축 최적화")
        laneLog(String(repeating: "=", count: 60))

        var eventLanes: [(event: Event, lane: Int)] = []
        var assignedEventIds = Set<ObjectIdentifier>()
        var currentLane = 0

        // 모든 일정이 배치될 때까지 반복
        while assignedEventIds.count < events.count {
            // 아직 배치되지 않은 일정들
            let remainingEvents = events.filter { !assignedEventIds.contains(ObjectIdentifier($0)) }

            // 💡 개선: 칸 수가 많은 일정부터 배치 (더 많은 칸을 왼쪽 레인에 배치하기 위함)
            // actualCellCount()로 정렬 (요일 선택 고려)
            let sortedRemaining = remainingEvents.sorted { event1, event2 in
                let cells1 = event1.actualCellCount()
                let cells2 = event2.actualCellCount()

                if cells1 != cells2 {
                    return cells1 > cells2  // 칸 수가 많은 것 우선
                }
                if event1.startDate != event2.startDate {
                    return event1.startDate < event2.startDate  // 시작일이 빠른 것 우선
                }
                return event1.endDate < event2.endDate
            }

            // 현재 레인에 배치할 일정들 (Dynamic Programming 방식)
            // 최대 칸 수를 채우는 조합 찾기
            var bestCombination: [Event] = []
            var bestTotalDays = 0

            // 백트래킹으로 최적 조합 찾기
            func findBestCombination(index: Int, currentCombination: [Event], currentDays: Int, lastEndDate: Date?) {
                // 현재 조합이 최선인지 확인
                if currentDays > bestTotalDays {
                    bestTotalDays = currentDays
                    bestCombination = currentCombination
                }

                // 모든 일정을 확인했으면 종료
                if index >= sortedRemaining.count {
                    return
                }

                let event = sortedRemaining[index]
                let calendar = Calendar.current
                let eventCells = event.actualCellCount()  // 요일 선택 고려

                // 이 일정을 추가할 수 있는지 확인
                var canAdd = false
                if let lastEnd = lastEndDate {
                    if let dayAfterLastEnd = calendar.date(byAdding: .day, value: 1, to: lastEnd),
                       event.startDate >= dayAfterLastEnd {
                        canAdd = true
                    }
                } else {
                    canAdd = true  // 첫 번째 일정
                }

                // 선택 1: 이 일정을 추가하는 경우
                // 다음 일정과 견줄 끝은 `effectiveEndDate()`다 — 무한 반복 일정은
                // endDate 뒤로도 1년치가 그려지므로, endDate로 재면 그 위에 겹쳐 놓인다.
                if canAdd {
                    var newCombination = currentCombination
                    newCombination.append(event)
                    findBestCombination(index: index + 1, currentCombination: newCombination, currentDays: currentDays + eventCells, lastEndDate: event.effectiveEndDate())
                }

                // 선택 2: 이 일정을 건너뛰는 경우
                findBestCombination(index: index + 1, currentCombination: currentCombination, currentDays: currentDays, lastEndDate: lastEndDate)
            }

            // 최적 조합 찾기 (일정이 너무 많으면 시간이 오래 걸릴 수 있으므로 제한)
            let useBacktracking = remainingEvents.count <= 15
            if useBacktracking {
                // 백트래킹으로 최적 조합 찾기
                findBestCombination(index: 0, currentCombination: [], currentDays: 0, lastEndDate: nil)
            } else {
                // Greedy 방식으로 빠르게 처리
                var laneEvents: [Event] = []
                var lastEndDate: Date? = nil

                for event in sortedRemaining {
                    let calendar = Calendar.current
                    if let lastEnd = lastEndDate {
                        if let dayAfterLastEnd = calendar.date(byAdding: .day, value: 1, to: lastEnd),
                           event.startDate >= dayAfterLastEnd {
                            laneEvents.append(event)
                            lastEndDate = event.effectiveEndDate()
                        }
                    } else {
                        laneEvents.append(event)
                        lastEndDate = event.effectiveEndDate()
                    }
                }
                bestCombination = laneEvents
            }

            let laneEvents = bestCombination

            // 💡 무한 루프 방지: 배치할 일정이 없으면 종료
            if laneEvents.isEmpty {
                laneLog("   ⚠️  더 이상 배치할 일정이 없습니다. 레인 할당 종료.")
                break
            }

            // 이 레인에 배치
            let totalDays = laneEvents.reduce(0) { sum, event in
                return sum + event.actualCellCount()  // 요일 선택 고려
            }

            for event in laneEvents {
                eventLanes.append((event: event, lane: currentLane))
                assignedEventIds.insert(ObjectIdentifier(event))
            }

            let method = useBacktracking ? "백트래킹" : "Greedy"
            laneLog("   🎨 레인 \(currentLane + 1): \(laneEvents.count)개 일정, \(totalDays)칸 [\(method)]")
            for event in laneEvents {
                let cells = event.actualCellCount()
                laneLog("      - '\(event.title)' (\(cells)칸)")
            }

            currentLane += 1
        }

        // 레인 순서대로 정렬 (왼쪽부터)
        let totalLanes = Set(eventLanes.map { $0.lane }).count

        // 점수 계산 (1번 레인: 10,000,000점/칸, 2번: 1,000,000점/칸, ...)
        var totalScore = 0
        for (event, lane) in eventLanes {
            let cells = event.actualCellCount()  // 요일 선택 고려
            let points = pointsPerCell(for: lane)
            let score = cells * points
            totalScore += score
        }

        laneLog("   ✅ 배치 완료: \(totalLanes)개 레인 사용 (1번~\(totalLanes)번)")
        laneLog("   📊 총 점수: \(totalScore.formatted())점")
        laneLog("      (1번 레인: 10,000,000점/칸, 2번: 1,000,000점/칸, 3번: 100,000점/칸, 4번: 10,000점/칸, 5번: 1,000점/칸, 6번: 100점/칸, 7번: 10점/칸)")

        // STEP: Gap Filling - 레인의 빈 구간을 짧은 일정으로 메우기
        laneLog("\n   🔧 Gap Filling: 레인의 빈 구간에 짧은 일정 배치")

        // Gap Filling 전 레인별 상세 정보 출력
        laneLog("\n   📋 [Gap Filling 전] 레인별 상세:")
        for lane in 0..<totalLanes {
            let eventsInLane = eventLanes.filter { $0.lane == lane }.map { $0.event }.sorted { $0.startDate < $1.startDate }
            laneLog("      레인 \(lane + 1): \(eventsInLane.count)개 일정")
            for event in eventsInLane {
                laneLog(laneLine(event))
            }
        }

        var gapFilledLanes = eventLanes
        var assignedSet = Set(eventLanes.map { ObjectIdentifier($0.event) })
        var unassignedEvents = events.filter { !assignedSet.contains(ObjectIdentifier($0)) }

        laneLog("\n      미배치 일정: \(unassignedEvents.count)개")
        for event in unassignedEvents {
            laneLog(laneLine(event))
        }

        var gapFilledCount = 0

        if !unassignedEvents.isEmpty {
            // 레인별로 배치 가능한 일정 찾기 (점수가 높은 레인부터 처리)
            for lane in 0..<totalLanes {
                laneLog("\n      🔍 레인 \(lane + 1) 분석 중...")
                let eventsInLane = gapFilledLanes.filter { $0.lane == lane }.map { $0.event }

                // 💡 개선: gap에 국한되지 않고, 레인 전체에서 배치 가능한 일정 찾기
                laneLog("         현재 레인의 일정: \(eventsInLane.count)개")
                for existingEvent in eventsInLane {
                    let weekdaysStr = formatWeekdays(existingEvent.selectedWeekdays)
                    laneLog("            - '\(existingEvent.title)' (\(weekdaysStr))")
                }

                laneLog("         미배치 일정 확인 중: \(unassignedEvents.count)개")
                for unassignedEvent in unassignedEvents {
                    let weekdaysStr = formatWeekdays(unassignedEvent.selectedWeekdays)
                    laneLog("            - '\(unassignedEvent.title)' (\(weekdaysStr)) 체크 중...")

                    // 겹침 확인
                    var canFit = true
                    for existingEvent in eventsInLane {
                        if eventsOverlap(unassignedEvent, existingEvent) {
                            let existingWeekdays = formatWeekdays(existingEvent.selectedWeekdays)
                            laneLog("               ❌ '\(existingEvent.title)' (\(existingWeekdays))와 겹침")
                            canFit = false
                            break
                        }
                    }
                    if canFit {
                        laneLog("               ✅ 배치 가능!")
                    }
                }

                let fittableEvents = unassignedEvents.filter { event in
                    guard !assignedSet.contains(ObjectIdentifier(event)) else { return false }

                    // ✅ 중요: 해당 레인의 모든 일정들과 겹치지 않는지 확인 (요일 고려)
                    let hasOverlap = eventsInLane.contains { eventsOverlap(event, $0) }
                    return !hasOverlap
                }.sorted { event1, event2 in
                    // 칸 수가 많은 것 우선 (점수 최대화)
                    event1.actualCellCount() > event2.actualCellCount()
                }

                // 이 레인에 **이번에 새로 넣은** 일정들. 후보들은 각자 원래 있던 일정과만
                // 견줘 봤을 뿐, 서로는 안 견줬다. 그대로 다 넣으면 서로 겹치는 둘이 한 레인에
                // 들어가고, 그 날 칸에는 둘 중 하나만 그려진다 — 두 개인데 한 줄로 보인다.
                var placedHere: [Event] = []

                // 배치 가능한 일정들을 모두 이 레인에 추가
                for event in fittableEvents {
                    guard !placedHere.contains(where: { eventsOverlap(event, $0) }) else {
                        laneLog("               ↩️  '\(event.title)': 방금 넣은 일정과 겹쳐 건너뜀")
                        continue
                    }
                    placedHere.append(event)
                    gapFilledLanes.append((event: event, lane: lane))
                    assignedSet.insert(ObjectIdentifier(event))
                    unassignedEvents.removeAll { ObjectIdentifier($0) == ObjectIdentifier(event) }

                    let cells = event.actualCellCount()
                    let weekdaysStr = formatWeekdays(event.selectedWeekdays)
                    laneLog("      🎯 레인 \(lane + 1)에 '\(event.title)' 배치 (\(cells)칸, \(weekdaysStr))")
                    gapFilledCount += 1
                }
            }

            if gapFilledCount > 0 {
                // Gap filling 후 점수 재계산
                var gapFilledScore = 0
                for (event, lane) in gapFilledLanes {
                    let cells = event.actualCellCount()
                    let points = pointsPerCell(for: lane)
                    gapFilledScore += cells * points
                }

                let gapImprovement = gapFilledScore - totalScore
                laneLog("      ✅ Gap Filling 완료: \(gapFilledCount)개 일정 배치, +\(gapImprovement.formatted())점 개선")
                totalScore = gapFilledScore

                // Gap Filling 후 레인별 상세 정보 출력
                laneLog("\n   📋 [Gap Filling 후] 레인별 상세:")
                let gapFilledTotalLanes = Set(gapFilledLanes.map { $0.lane }).count
                for lane in 0..<gapFilledTotalLanes {
                    let eventsInLane = gapFilledLanes.filter { $0.lane == lane }.map { $0.event }.sorted { $0.startDate < $1.startDate }
                    laneLog("      레인 \(lane + 1): \(eventsInLane.count)개 일정")
                    for event in eventsInLane {
                        laneLog(laneLine(event))
                    }
                }
            } else {
                laneLog("      ⏭️  Gap Filling 기회 없음")
            }
        } else {
            laneLog("      ⏭️  미배치 일정 없음")
        }

        // STEP: 압축 (Compaction) - 긴 일정을 왼쪽으로, 짧은 일정을 오른쪽으로
        laneLog("\n   🔄 압축 시작: 긴 일정 왼쪽 배치로 점수 최적화")
        var compactedLanes = gapFilledLanes
        var changed = true
        var iteration = 0

        while changed && iteration < 100 {  // 💡 개선: 최대 100번 반복 (변화가 없으면 자동 종료)
            changed = false
            iteration += 1

            // PART 1: 칸 수가 많은 일정부터 빈 왼쪽 레인으로 이동
            let sortedIndices = compactedLanes.enumerated().sorted { idx1, idx2 in
                let cells1 = idx1.element.event.actualCellCount()
                let cells2 = idx2.element.event.actualCellCount()
                return cells1 > cells2  // 칸 수가 많은 것부터
            }.map { $0.offset }

            for i in sortedIndices {
                let (event, currentLane) = compactedLanes[i]

                // 왼쪽 레인들을 확인 (0부터 currentLane-1까지)
                for targetLane in 0..<currentLane {
                    let eventsInTargetLane = compactedLanes.filter { $0.lane == targetLane }.map { $0.event }
                    let hasOverlap = eventsInTargetLane.contains { eventsOverlap(event, $0) }

                    if !hasOverlap {
                        let cells = event.actualCellCount()
                        laneLog("      ↩️  '\(event.title)' (\(cells)칸): 레인 \(currentLane + 1) → 레인 \(targetLane + 1)")
                        compactedLanes[i] = (event: event, lane: targetLane)
                        changed = true
                        break
                    }
                }
            }

            // PART 2: 레인 간 스왑 - 오른쪽에 칸 수가 많은 일정, 왼쪽에 적은 일정이 있으면 스왑
            for i in 0..<compactedLanes.count {
                let (event1, lane1) = compactedLanes[i]
                let cells1 = event1.actualCellCount()

                for j in 0..<compactedLanes.count {
                    if i == j { continue }
                    let (event2, lane2) = compactedLanes[j]
                    let cells2 = event2.actualCellCount()

                    // event1이 더 오른쪽 레인에 있고, 칸 수가 더 많으면 스왑 고려
                    if lane1 > lane2 && cells1 > cells2 {
                        // 스왑해도 겹치지 않는지 확인
                        // event1을 lane2에, event2를 lane1에 배치
                        let otherInLane2 = compactedLanes.filter { $0.lane == lane2 && !isSameEvent($0.event, event2) }.map { $0.event }
                        let otherInLane1 = compactedLanes.filter { $0.lane == lane1 && !isSameEvent($0.event, event1) }.map { $0.event }

                        let event1CanGoToLane2 = !otherInLane2.contains { eventsOverlap(event1, $0) }
                        let event2CanGoToLane1 = !otherInLane1.contains { eventsOverlap(event2, $0) }

                        if event1CanGoToLane2 && event2CanGoToLane1 {
                            laneLog("      🔄 스왑: '\(event1.title)' (\(cells1)칸) ↔ '\(event2.title)' (\(cells2)칸) | 레인 \(lane1 + 1) ↔ 레인 \(lane2 + 1)")
                            compactedLanes[i] = (event: event1, lane: lane2)
                            compactedLanes[j] = (event: event2, lane: lane1)
                            changed = true
                        }
                    }
                }
            }
        }

        // 압축 후 점수 재계산
        var compactedScore = 0
        var laneScores: [Int: Int] = [:]  // 레인별 점수 저장
        var laneCells: [Int: Int] = [:]   // 레인별 칸 수 저장
        for (event, lane) in compactedLanes {
            let cells = event.actualCellCount()  // 요일 선택 고려
            let points = pointsPerCell(for: lane)
            let score = cells * points
            compactedScore += score
            laneScores[lane, default: 0] += score
            laneCells[lane, default: 0] += cells
        }

        let improvement = compactedScore - totalScore
        let finalLanes = Set(compactedLanes.map { $0.lane }).count

        laneLog("   ✅ 압축 완료: \(iteration)회 반복")
        laneLog("   📊 최종 점수: \(compactedScore.formatted())점 (개선: +\(improvement.formatted())점)")
        laneLog("   🎯 최종 레인 사용: \(finalLanes)개 (1번~\(finalLanes)번)")
        laneLog("\n   📋 레인별 상세:")
        for lane in 0..<finalLanes {
            let score = laneScores[lane] ?? 0
            let cells = laneCells[lane] ?? 0
            let pointPerCell = pointsPerCell(for: lane)
            laneLog("      레인 \(lane + 1): \(cells)칸 → \(score.formatted())점 (칸당 \(pointPerCell.formatted())점)")
        }
        laneLog("      " + String(repeating: "-", count: 40))
        laneLog("      총합: \(compactedScore.formatted())점")

        // 최종 레인별 일정 상세 출력
        laneLog("\n   📋 [최종] 레인별 일정 상세:")
        for lane in 0..<finalLanes {
            let eventsInLane = compactedLanes.filter { $0.lane == lane }.map { $0.event }.sorted { $0.startDate < $1.startDate }
            laneLog("      레인 \(lane + 1): \(eventsInLane.count)개 일정")
            for event in eventsInLane {
                laneLog(laneLine(event))
            }
        }
        laneLog(String(repeating: "=", count: 60) + "\n")

        // STEP: 무리마다 왼쪽부터 다시 센다.
        //
        // 레인 번호는 앱 전체에서 하나로 매겨져 있었다. 그래서 7월에 일정이 둘뿐이어도 그 둘이
        // 3·4번 레인이면 7월 화면은 노랑부터 시작하고 1·2번 칸은 끝까지 비어 있었다.
        // 그 자리를 잡고 있는 일정은 9월에 있어서 7월 화면에는 보이지도 않는다.
        //
        // 그래서 **서로 날짜가 닿는 일정끼리 한 무리**로 묶고, 무리마다 레인을 0번부터 다시 센다.
        // 한 무리 안에서는 누가 몇 번인지가 그대로라 줄이 도중에 옆으로 꺾이지 않는다.
        // 무리가 다르면 날짜가 아예 안 겹치므로, 같은 1번 레인을 써도 한 칸에서 만나지 않는다.
        // 결국 일정이 있는 곳은 어디서나 빨강부터 시작한다.
        compactedLanes = renumberPerCluster(compactedLanes)

        // 레인 할당 정보 저장 (압축된 결과 사용)
        var assignments: [String: Int] = [:]
        var indexInLane: [String: Int] = [:]
        var eventCounts: [Int: Int] = [:]

        // 레인별로 이벤트를 그룹화하고 인덱스 부여
        var laneGroups: [Int: [Event]] = [:]
        for (event, lane) in compactedLanes {
            assignments[event.laneKey] = lane
            if laneGroups[lane] == nil {
                laneGroups[lane] = []
            }
            laneGroups[lane]?.append(event)
        }

        // 각 레인 내에서 시작 날짜 순으로 정렬 후 인덱스 부여
        for (lane, events) in laneGroups {
            let sortedEvents = events.sorted { $0.startDate < $1.startDate }
            eventCounts[lane] = sortedEvents.count

            for (index, event) in sortedEvents.enumerated() {
                indexInLane[event.laneKey] = index
            }
        }

        self.eventLaneAssignments = assignments
        self.eventIndexInLane = indexInLane
        self.laneEventCounts = eventCounts

        // 압축된 결과로 정렬
        let compactedResult = compactedLanes.sorted { $0.lane < $1.lane }.map { $0.event }
        return compactedResult
    }

    /// 레인 배정 과정을 눈으로 따라가기 위한 기록. **출시 빌드에서는 아무 일도 안 한다** —
    /// 메시지는 `@autoclosure` 라 출시 빌드에서는 만들지도 않는다.
    private func laneLog(_ message: @autoclosure () -> String) {
#if DEBUG
        print(message())
#endif
    }

    /// 레인 기록의 일정 한 줄. `laneLog` 안에서만 만들어진다 — 출시 빌드에서는 날짜 글자도 칸 수도 세지 않는다.
    /// ⚠️ 재료를 `laneLog` 바깥에서 먼저 만들면 출시 빌드에서도 일정마다 그 값이 든다(전에 그랬다).
    private func laneLine(_ event: Event) -> String {
        "         - '\(event.title)' (\(event.startDate.formatted(template: "Md"))~\(event.endDate.formatted(template: "Md")), "
            + "\(event.actualCellCount())칸, \(formatWeekdays(event.selectedWeekdays)))"
    }

    // 두 일정이 겹치는지 확인
    /// 두 일정이 **한 레인을 같이 쓸 수 없는가.**
    ///
    /// 재는 자는 화면이다. 한 칸(날짜×레인)에는 일정 하나만 그려지므로
    /// (→ `DateRow.getEventForLane`), 그 칸을 둘이 원하면 겹친 것이다.
    ///
    /// ⚠️ 그래서 **'종료일까지 이어 칠하기'가 켜져 있으면 기간 전체가 그 칸을 쓴다.**
    ///    예전에는 '실제로 하는 날'만 견줬다. 그러면 마감 하루만 진한 두 일정
    ///    (할 일에서 그은 줄이 늘 그렇다 → TodoEventBridge.workDayRule)은
    ///    진한 날이 안 겹친다는 이유로 한 레인에 들어가고, 화면에서는 옅은 기간 칸이
    ///    서로를 덮어 **두 일정이 한 줄로** 보인다. 8/29~9/29짜리와 8/31~9/7짜리가
    ///    한 줄에 겹쳐 나오던 것이 이것이다.
    ///
    /// 이어 칠하기를 끄면 옅은 칸이 없으므로, 그때만 '하는 날'로 잰다.
    private func eventsOverlap(_ event1: Event, _ event2: Event) -> Bool {
        // ⚠️ 끝나는 날은 `effectiveEndDate()`로 본다. 무한 반복 일정은 `endDate`가
        //    지나 있어도 화면에는 1년치가 그려지므로(→ Event.effectiveEndDate),
        //    `endDate`로 재면 "안 겹친다"고 답하고 한 레인에 겹쳐 들어간다.
        let end1 = event1.effectiveEndDate()
        let end2 = event2.effectiveEndDate()

        // 날짜 범위가 겹치지 않으면 false
        guard event1.startDate <= end2 && event2.startDate <= end1 else {
            return false
        }

        // 기간 전체가 칸을 차지한다 — 범위가 겹치면 그것으로 끝이다.
        // 기간을 안 칠하는 줄(캘린더·맥 계획·끝없는 반복 → Event.carriesSpan)은 하는 날만 칸을 쓴다.
        if fillSpanToEndDate && event1.carriesSpan && event2.carriesSpan { return true }
        func claims(_ event: Event, _ date: Date) -> Bool {
            event.occursOn(date: date) || (fillSpanToEndDate && event.spansOn(date: date))
        }

        // 💡 개선: 실제로 두 일정이 동시에 활성화되는 날짜가 있는지 확인
        let calendar = Calendar.current
        let overlapStart = max(event1.startDate, event2.startDate)
        let overlapEnd = min(end1, end2)

        // 겹치는 날짜 범위를 순회하며 실제 겹침 확인
        var currentDate = overlapStart
        while currentDate <= overlapEnd {
            // 두 일정이 모두 이 날짜에 활성화되는지 확인
            if claims(event1, currentDate) && claims(event2, currentDate) {
                return true  // 실제로 겹치는 날짜 발견!
            }

            // 다음 날로 이동
            guard let nextDate = calendar.date(byAdding: .day, value: 1, to: currentDate) else {
                break
            }
            currentDate = nextDate
        }

        // 겹치는 날짜가 하나도 없음
        return false
    }

    /// 날짜가 서로 닿는 일정끼리 묶어, 묶음마다 레인 번호를 0번부터 다시 매긴다.
    ///
    /// 번호만 바꾼다 — 누가 누구와 같은 레인인지, 누가 누구보다 왼쪽인지는 그대로다.
    /// 한 묶음은 날짜가 이어져 있는 덩어리라, 다른 묶음과 같은 번호를 써도 한 칸에서 만나지 않는다.
    private func renumberPerCluster(_ lanes: [(event: Event, lane: Int)]) -> [(event: Event, lane: Int)] {
        guard !lanes.isEmpty else { return lanes }

        // 시작일 순으로 훑으며, 지금까지의 가장 늦은 끝보다 늦게 시작하면 거기서 묶음이 갈린다.
        let sorted = lanes.enumerated().sorted { $0.element.event.startDate < $1.element.event.startDate }
        var clusters: [[Int]] = []      // 묶음마다 lanes 배열에서의 자리
        var current: [Int] = []
        var reach: Date? = nil

        for item in sorted {
            let start = item.element.event.startDate
            let end = item.element.event.effectiveEndDate()
            if let reachEnd = reach, start > reachEnd {
                clusters.append(current)
                current = []
                reach = nil
            }
            current.append(item.offset)
            reach = max(reach ?? end, end)
        }
        if !current.isEmpty { clusters.append(current) }

        var result = lanes
        for cluster in clusters {
            let used = Set(cluster.map { lanes[$0].lane }).sorted()
            let renumbered = Dictionary(uniqueKeysWithValues: used.enumerated().map { ($1, $0) })
            guard used.first != 0 || used.last != used.count - 1 else { continue }
            for index in cluster {
                result[index] = (event: lanes[index].event, lane: renumbered[lanes[index].lane] ?? lanes[index].lane)
            }
            let titles = cluster.map { lanes[$0].event.title }.prefix(3).joined(separator: ", ")
            let fromLanes = used.map { $0 + 1 }
            let toLanes = used.indices.map { $0 + 1 }
            AppLog.schedule.debug("   ⬅️  묶음(\(cluster.count)개: \(titles)…) 레인 \(fromLanes) → \(toLanes)")
        }
        return result
    }

    /// 두 일정이 **같은 일정인지**.
    ///
    /// ⚠️ 예전에는 색으로 비교했다. 팔레트에서 고른 색은 여러 일정이 나눠 쓰므로,
    ///    겹침 검사에서 "자기 자신"을 빼려던 자리가 **같은 색 남의 일정까지** 빼 버렸다.
    ///    그러면 실제로 겹치는 줄이 안 겹친다고 판정되어 한 레인에 같이 들어간다.
    private func isSameEvent(_ event1: Event, _ event2: Event) -> Bool {
        event1.persistentModelID == event2.persistentModelID
    }

    // 요일 배열을 문자열로 포맷 (예: "월,수,금" 또는 "모든 요일")
    private func formatWeekdays(_ weekdays: [Int]?) -> String {
        guard let weekdays = weekdays, !weekdays.isEmpty else {
            return String(localized: "모든 요일")
        }

        // 요일 이름은 손으로 적지 않는다 — 달력이 기기 언어로 이미 들고 있다.
        let weekdayNames = Calendar.current.shortWeekdaySymbols
        let sortedWeekdays = weekdays.sorted()
        let names = sortedWeekdays.compactMap { weekday -> String? in
            guard weekday >= 1 && weekday <= 7 else { return nil }
            return weekdayNames[weekday - 1]
        }

        return names.joined(separator: ",")
    }
    
    // MARK: - Schedule Intelligence

    // 자유시간 분석 결과
    struct FreeTimeSlot {
        var startDate: Date
        var endDate: Date
        var availableHours: Double  // 하루 평균 자유시간
        var score: Double           // 추천 점수 (높을수록 좋음)
        /// **이 일정을 넣고 나면** 하루가 평균 몇 %나 차는가 (1.0 = 잘 시간 뺀 하루가 꽉 참).
        /// 추천을 고를 때 봐야 하는 숫자는 '지금 얼마나 비었나'가 아니라 이것이다.
        var projectedUtilization: Double
    }

    // 날짜별 자유시간 분석
    /// - Parameter excluded: 셈에서 뺄 일정 — 그 일정을 고치는 중이면 제 몫까지 세어 자리가 좁아 보인다.
    func analyzeFreeTime(from startDate: Date, to endDate: Date, excluding excluded: Event? = nil) -> [Date: Double] {
        let calendar = Calendar.current
        let events = fetchEvents().filter { $0 !== excluded }
        var freeTimeByDate: [Date: Double] = [:]

        var currentDate = calendar.startOfDay(for: startDate)
        let end = calendar.startOfDay(for: endDate)

        while currentDate <= end {
            let eventsOnDate = events.filter { $0.occursOn(date: currentDate) }
            let totalHours = eventsOnDate.reduce(0.0) { $0 + $1.hoursPerDay }
            let availableHours = max(0, 24.0 - sleepHoursPerDay - totalHours)
            freeTimeByDate[currentDate] = availableHours

            guard let nextDate = calendar.date(byAdding: .day, value: 1, to: currentDate) else { break }
            currentDate = nextDate
        }

        return freeTimeByDate
    }

    // 일정 추천 알고리즘
    // 새 일정을 언제 배치하면 좋을지 추천 (자유시간 + 중요도 + 균형 고려)
    //
    // ⚠️ 이 함수는 한때 "가장 한가한 날에 넣으세요"라고 말했다 —
    //    `slotScore += avgAvailableHours * 5.0`, 자유시간이 많을수록 고득점이고 상한이 없었다.
    //    그건 아낀 시간을 다시 일로 채우는 쪽으로 미는 점수다(시간 사용 리바운드 효과:
    //    Binswanger 2001, Jalas — 시간 절약 기술은 자유 시간을 만들지 않고 다른 활동에 흡수된다).
    //    지금은 목표선(가동률 80%)을 넘기지 않는가를 먼저 보고, 넘어가면 감점한다.
    //    여유는 메울 구멍이 아니라 지킬 자산이다 (→ LoadLevel).
    func recommendScheduleSlots(
        duration: Int,  // 일정 기간 (일 단위)
        hoursPerDay: Double,
        importance: EventImportance,
        selectedWeekdays: [Int]?,
        excluding excluded: Event? = nil   // 고치는 중인 일정 — 제 몫은 빼고 본다
    ) -> [FreeTimeSlot] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        // 향후 3개월 범위에서 추천
        guard let searchEnd = calendar.date(byAdding: .month, value: 3, to: today) else {
            return []
        }

        let freeTimeAnalysis = analyzeFreeTime(from: today, to: searchEnd, excluding: excluded)
        let events = fetchEvents().filter { $0 !== excluded }

        var recommendations: [FreeTimeSlot] = []
        var currentDate = today

        // 가능한 모든 시작일 후보 탐색
        while currentDate <= searchEnd {
            guard let slotEnd = calendar.date(byAdding: .day, value: duration - 1, to: currentDate) else {
                break
            }

            if slotEnd > searchEnd {
                break
            }

            // 이 슬롯의 점수 계산
            var slotScore = 0.0
            var totalAvailableHours = 0.0
            var totalProjected = 0.0
            var validDays = 0
            let capacity = max(1.0, 24.0 - sleepHoursPerDay)

            var checkDate = currentDate
            while checkDate <= slotEnd {
                // 요일 체크
                let weekday = calendar.component(.weekday, from: checkDate)
                if let weekdays = selectedWeekdays, !weekdays.isEmpty {
                    if !weekdays.contains(weekday) {
                        guard let nextDate = calendar.date(byAdding: .day, value: 1, to: checkDate) else { break }
                        checkDate = nextDate
                        continue
                    }
                }

                let availableHours = freeTimeAnalysis[checkDate] ?? 0
                totalAvailableHours += availableHours
                validDays += 1

                // 이 일정을 넣고 나면 이 날은 얼마나 차는가.
                let used = max(0, capacity - availableHours)
                let projected = (used + hoursPerDay) / capacity
                totalProjected += projected

                if projected > 1.0 {
                    slotScore -= 120.0  // 물리적으로 안 들어간다
                } else if projected > LoadLevel.tightThreshold {
                    // 80%를 넘는 만큼 가파르게 깎는다. 90%면 대기 시간이 이미 두 배다.
                    slotScore -= (projected - LoadLevel.tightThreshold) * 300.0
                } else {
                    slotScore += 10.0  // 목표선 아래면 그것으로 충분하다
                }

                guard let nextDate = calendar.date(byAdding: .day, value: 1, to: checkDate) else { break }
                checkDate = nextDate
            }

            if validDays == 0 {
                guard let nextDate = calendar.date(byAdding: .day, value: 1, to: currentDate) else { break }
                currentDate = nextDate
                continue
            }

            let avgAvailableHours = totalAvailableHours / Double(validDays)
            let avgProjected = totalProjected / Double(validDays)

            // 여유 점수. **많을수록 좋은 게 아니라, 목표선 아래에 있는가만 본다.**
            // 예전의 `avgAvailableHours * 5.0`은 빈 날일수록 높은 점수를 줘서
            // 아낀 시간을 곧바로 다시 채우게 만들었다. 상한이 없는 점수는 결국
            // 가동률을 100%로 밀어붙인다.
            // 날짜를 고르게 퍼뜨리는 일은 아래 밀집도 패널티가 이미 맡고 있다.
            if avgProjected <= LoadLevel.tightThreshold {
                slotScore += 40.0
            } else {
                slotScore -= (avgProjected - LoadLevel.tightThreshold) * 200.0
            }

            // 중요도 점수 (중요한 일정은 빠른 날짜 선호)
            let daysFromNow = calendar.dateComponents([.day], from: today, to: currentDate).day ?? 0
            if importance == .high {
                slotScore += max(0, 100.0 - Double(daysFromNow) * 2.0)  // 빠를수록 좋음
            } else if importance == .medium {
                slotScore += max(0, 50.0 - Double(daysFromNow) * 1.0)
            } else {
                slotScore += 20.0  // 낮은 중요도는 날짜 상관없음
            }

            // 일정 밀집도 패널티 (일정이 몰려있으면 점수 감소)
            checkDate = currentDate
            var nearbyEvents = 0
            // 전후 7일 확인
            for dayOffset in -7...7 {
                guard let nearDate = calendar.date(byAdding: .day, value: dayOffset, to: currentDate) else { continue }
                let eventsOnDate = events.filter { $0.occursOn(date: nearDate) }
                nearbyEvents += eventsOnDate.count
            }
            slotScore -= Double(nearbyEvents) * 3.0  // 주변에 일정이 많으면 감점

            // 주말 보너스 (여유로운 일정에 좋음)
            if importance == .low {
                checkDate = currentDate
                while checkDate <= slotEnd {
                    let weekday = calendar.component(.weekday, from: checkDate)
                    if weekday == 1 || weekday == 7 {  // 일요일 or 토요일
                        slotScore += 5.0
                    }
                    guard let nextDate = calendar.date(byAdding: .day, value: 1, to: checkDate) else { break }
                    checkDate = nextDate
                }
            }

            recommendations.append(FreeTimeSlot(
                startDate: currentDate,
                endDate: slotEnd,
                availableHours: avgAvailableHours,
                score: slotScore,
                projectedUtilization: avgProjected
            ))

            guard let nextDate = calendar.date(byAdding: .day, value: 1, to: currentDate) else { break }
            currentDate = nextDate
        }

        // 점수 순으로 정렬하여 상위 10개 반환
        return recommendations.sorted { $0.score > $1.score }.prefix(10).map { $0 }
    }

    // 일정 분산 제안
    // 몰려있는 일정을 자동으로 재배치하여 균형잡힌 스케줄 생성
    func suggestScheduleBalancing() -> [Event: Date] {
        let calendar = Calendar.current
        let events = fetchEvents()
        var suggestions: [Event: Date] = [:]  // Event -> 새로운 추천 시작일

        // 날짜별 부하 분석 (가중치 고려)
        let freeTimeAnalysis = analyzeFreeTime(from: currentStartDate, to: currentEndDate)
        var dailyLoad: [Date: Double] = [:]

        for (date, _) in freeTimeAnalysis {
            let eventsOnDate = events.filter { $0.occursOn(date: date) }
            let load = eventsOnDate.reduce(0.0) { $0 + $1.hoursPerDay * $1.importance.weight }
            dailyLoad[date] = load
        }

        // 부하가 높은 날짜 찾기 (평균의 1.5배 이상)
        let avgLoad = dailyLoad.values.reduce(0.0, +) / Double(max(1, dailyLoad.count))
        let threshold = avgLoad * 1.5

        var overloadedDates: [Date] = []
        for (date, load) in dailyLoad {
            if load > threshold {
                overloadedDates.append(date)
            }
        }

        AppLog.schedule.debug("📊 [Balance] 평균 부하: \(avgLoad), 임계값: \(threshold)")
        AppLog.schedule.notice("🔴 [Balance] 과부하 날짜: \(overloadedDates.count)개")

        // 과부하 날짜의 일정 중 이동 가능한 것 찾기
        for date in overloadedDates {
            let eventsOnDate = events.filter { $0.occursOn(date: date) }
                .sorted { $0.importance.weight < $1.importance.weight }  // 중요도 낮은 것부터

            for event in eventsOnDate {
                // 중요도가 낮거나 중간인 일정만 이동 제안
                if event.importance == .high {
                    continue
                }

                // 새로운 시작일 추천
                let duration = calendar.dateComponents([.day], from: event.startDate, to: event.endDate).day ?? 0 + 1
                let recommendations = recommendScheduleSlots(
                    duration: duration,
                    hoursPerDay: event.hoursPerDay,
                    importance: event.importance,
                    selectedWeekdays: event.selectedWeekdays
                )

                // 원래 날짜와 다른 추천 찾기
                if let bestSlot = recommendations.first(where: { $0.startDate != event.startDate }) {
                    suggestions[event] = bestSlot.startDate
                    AppLog.schedule.debug("💡 [Balance] '\(event.title)' 이동 제안: \(event.startDate) → \(bestSlot.startDate)")
                }
            }
        }

        return suggestions
    }

    // 일정 분산 적용
    func applyScheduleBalancing(suggestions: [Event: Date]) {
        let calendar = Calendar.current

        for (event, newStartDate) in suggestions {
            let duration = calendar.dateComponents([.day], from: event.startDate, to: event.endDate).day ?? 0
            guard let newEndDate = calendar.date(byAdding: .day, value: duration, to: newStartDate) else {
                continue
            }

            AppLog.schedule.debug("🔄 [Balance] '\(event.title)' 이동 적용: \(event.startDate) → \(newStartDate)")
            event.startDate = calendar.startOfDay(for: newStartDate)
            event.endDate = calendar.startOfDay(for: newEndDate)
        }

        // 변경사항 저장
        guard let context = modelContext else { return }
        do {
            try context.save()
            dataRefreshTrigger = UUID()
            AppLog.schedule.notice("✅ [Balance] 일정 분산 완료: \(suggestions.count)개 일정 이동")
        } catch {
            AppLog.schedule.error("❌ [Balance] 저장 실패: \(String(describing: error), privacy: .public)")
        }
    }

    // MARK: - Statistics

    func calculateStatistics() -> EventStatistics {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        // 모든 이벤트 가져오기 (showPastEvents 설정 무시하고 전체 통계)
        guard let context = modelContext else {
            return EventStatistics()
        }

        let descriptor = FetchDescriptor<Event>(sortBy: [SortDescriptor(\.startDate)])
        guard let allEvents = try? context.fetch(descriptor) else {
            return EventStatistics()
        }

        var stats = EventStatistics()

        // 전체 통계
        stats.totalEvents = allEvents.count
        stats.activeEvents = allEvents.filter { event in
            if event.isInfinite { return true }
            return event.effectiveEndDate() >= today
        }.count
        stats.completedEvents = allEvents.filter { event in
            if event.isInfinite { return false }
            return event.effectiveEndDate() < today
        }.count
        stats.infiniteEvents = allEvents.filter { $0.isInfinite }.count

        // 중요도별 통계
        stats.highImportanceCount = allEvents.filter { $0.importance == .high }.count
        stats.mediumImportanceCount = allEvents.filter { $0.importance == .medium }.count
        stats.lowImportanceCount = allEvents.filter { $0.importance == .low }.count

        // 시간 통계 (무한 반복은 30일 기준)
        var totalHours = 0.0
        for event in allEvents {
            let endDate: Date
            if event.isInfinite {
                // 무한 반복은 30일만 계산
                endDate = calendar.date(byAdding: .day, value: 30, to: event.startDate) ?? event.startDate
            } else {
                endDate = event.effectiveEndDate()
            }

            let days = calendar.dateComponents([.day], from: event.startDate, to: endDate).day ?? 0
            let actualDays = days + 1
            totalHours += event.hoursPerDay * Double(actualDays)
        }
        stats.totalHours = totalHours
        stats.averageHoursPerEvent = allEvents.isEmpty ? 0 : totalHours / Double(allEvents.count)

        // 하루 평균 시간 계산 (전체 기간 중 평균)
        if let earliestStart = allEvents.map({ $0.startDate }).min(),
           let latestEnd = allEvents.map({ $0.effectiveEndDate() }).max() {
            let totalDays = calendar.dateComponents([.day], from: earliestStart, to: latestEnd).day ?? 0 + 1
            stats.averageHoursPerDay = totalDays > 0 ? totalHours / Double(totalDays) : 0
        }

        // 가장 바쁜 날 찾기
        if let earliestStart = allEvents.map({ $0.startDate }).min(),
           let latestEnd = allEvents.map({ $0.effectiveEndDate() }).max() {

            var maxHours = 0.0
            var maxCount = 0
            var busiestDate: Date?

            var currentDate = earliestStart
            while currentDate <= latestEnd {
                let eventsOnDate = allEvents.filter { $0.occursOn(date: currentDate) }
                let hoursOnDate = eventsOnDate.reduce(0.0) { $0 + $1.hoursPerDay }
                let countOnDate = eventsOnDate.count

                if hoursOnDate > maxHours {
                    maxHours = hoursOnDate
                    maxCount = countOnDate
                    busiestDate = currentDate
                }

                guard let nextDate = calendar.date(byAdding: .day, value: 1, to: currentDate) else { break }
                currentDate = nextDate
            }

            stats.busiestDate = busiestDate
            stats.busiestDateHours = maxHours
            stats.busiestDateEventCount = maxCount
        }

        // 요일별 분포 계산 (무한 반복은 30일 기준, 주간 평균으로 표시)
        var weekdayCount: [Int: Int] = [:]  // 요일별 총 일정 수
        var weekdayOccurrences: [Int: Int] = [:]  // 요일별 해당 요일이 나타난 횟수

        // 전체 날짜 범위 계산
        if let earliestStart = allEvents.map({ $0.startDate }).min(),
           let latestEnd = allEvents.map({
               if $0.isInfinite {
                   return calendar.date(byAdding: .day, value: 30, to: $0.startDate) ?? $0.startDate
               } else {
                   return $0.effectiveEndDate()
               }
           }).max() {

            // 전체 기간의 각 요일 발생 횟수 계산
            var scanDate = earliestStart
            while scanDate <= latestEnd {
                let weekday = calendar.component(.weekday, from: scanDate)
                weekdayOccurrences[weekday, default: 0] += 1

                guard let nextDate = calendar.date(byAdding: .day, value: 1, to: scanDate) else { break }
                scanDate = nextDate
            }

            // 전체 주 수 계산
            let totalDays = calendar.dateComponents([.day], from: earliestStart, to: latestEnd).day ?? 0
            stats.totalWeeks = max(1, (totalDays + 1) / 7)
        }

        // 각 일정별 요일 카운트
        for event in allEvents {
            var currentDate = event.startDate
            let endDate: Date
            if event.isInfinite {
                // 무한 반복은 30일만 계산
                endDate = calendar.date(byAdding: .day, value: 30, to: event.startDate) ?? event.startDate
            } else {
                endDate = event.effectiveEndDate()
            }

            while currentDate <= endDate {
                if event.occursOn(date: currentDate) {
                    let weekday = calendar.component(.weekday, from: currentDate)
                    weekdayCount[weekday, default: 0] += 1
                }

                guard let nextDate = calendar.date(byAdding: .day, value: 1, to: currentDate) else { break }
                currentDate = nextDate
            }
        }

        // 주간 평균 계산
        var weekdayAverage: [Int: Double] = [:]
        for weekday in 1...7 {
            let count = weekdayCount[weekday] ?? 0
            let occurrences = weekdayOccurrences[weekday] ?? 1
            let weeks = Double(occurrences) / 7.0  // 해당 요일이 나타난 주 수
            weekdayAverage[weekday] = weeks > 0 ? Double(count) / weeks : 0
        }
        stats.weekdayDistribution = weekdayAverage

        // 레인별 분포 계산
        let laneAssignedEvents = assignLanesToEvents()
        var laneDist: [Int: Int] = [:]
        for event in laneAssignedEvents {
            if let lane = eventLaneAssignments[event.laneKey] {
                laneDist[lane, default: 0] += 1
            }
        }
        stats.laneDistribution = laneDist

        // 가장 긴/짧은 일정 (무한 반복은 30일 기준)
        if !allEvents.isEmpty {
            let sortedByDuration = allEvents.sorted { event1, event2 in
                let endDate1: Date
                if event1.isInfinite {
                    endDate1 = calendar.date(byAdding: .day, value: 30, to: event1.startDate) ?? event1.startDate
                } else {
                    endDate1 = event1.effectiveEndDate()
                }

                let endDate2: Date
                if event2.isInfinite {
                    endDate2 = calendar.date(byAdding: .day, value: 30, to: event2.startDate) ?? event2.startDate
                } else {
                    endDate2 = event2.effectiveEndDate()
                }

                let days1 = calendar.dateComponents([.day], from: event1.startDate, to: endDate1).day ?? 0
                let days2 = calendar.dateComponents([.day], from: event2.startDate, to: endDate2).day ?? 0
                return days1 < days2
            }

            stats.shortestEvent = sortedByDuration.first
            stats.longestEvent = sortedByDuration.last
        }

        return stats
    }

    // MARK: - Sample Data

    func addSampleEvents() {
        AppLog.schedule.notice("🎯 [ViewModel] 샘플 데이터 추가 시작")

        // 기존 샘플 데이터가 있으면 중복 추가 방지
        let existingEvents = fetchEvents()
        let sampleTitles = [String(localized: "프로젝트 A"), String(localized: "프로젝트 B"),
                            String(localized: "출장"), String(localized: "교육 프로그램"),
                            String(localized: "컨퍼런스")]
        let existingSampleEvents = existingEvents.filter { sampleTitles.contains($0.title) }

        if !existingSampleEvents.isEmpty {
            AppLog.schedule.warning("⚠️ [ViewModel] 샘플 데이터가 이미 존재합니다. 중복 추가를 건너뜁니다.")
            return
        }

        let calendar = Calendar.current
        let today = Date()

        // 샘플 이벤트 1: 프로젝트 A (오늘부터 10일간)
        guard let projectAEnd = calendar.date(byAdding: .day, value: 10, to: today) else { return }
        let projectA = Event(
            title: String(localized: "프로젝트 A"),
            startDate: today,
            endDate: projectAEnd,
            color: "#FF3B30",
            hoursPerDay: 8.0
        )
        addEvent(projectA)

        // 샘플 이벤트 2: 프로젝트 B (5일 후부터 12일간)
        guard let projectBStart = calendar.date(byAdding: .day, value: 5, to: today),
              let projectBEnd = calendar.date(byAdding: .day, value: 17, to: today) else { return }
        let projectB = Event(
            title: String(localized: "프로젝트 B"),
            startDate: projectBStart,
            endDate: projectBEnd,
            color: "#FF9500",
            hoursPerDay: 6.0
        )
        addEvent(projectB)

        // 샘플 이벤트 3: 출장 (7일 후부터 3일간)
        guard let tripStart = calendar.date(byAdding: .day, value: 7, to: today),
              let tripEnd = calendar.date(byAdding: .day, value: 10, to: today) else { return }
        let trip = Event(
            title: String(localized: "출장"),
            startDate: tripStart,
            endDate: tripEnd,
            color: "#FFCC00",
            hoursPerDay: 10.0
        )
        addEvent(trip)

        // 샘플 이벤트 4: 교육 프로그램 (15일 후부터 5일간)
        guard let trainingStart = calendar.date(byAdding: .day, value: 15, to: today),
              let trainingEnd = calendar.date(byAdding: .day, value: 20, to: today) else { return }
        let training = Event(
            title: String(localized: "교육 프로그램"),
            startDate: trainingStart,
            endDate: trainingEnd,
            color: "#34C759",
            hoursPerDay: 7.0
        )
        addEvent(training)

        // 샘플 이벤트 5: 컨퍼런스 (18일 후부터 4일간)
        guard let confStart = calendar.date(byAdding: .day, value: 18, to: today),
              let confEnd = calendar.date(byAdding: .day, value: 22, to: today) else { return }
        let conference = Event(
            title: String(localized: "컨퍼런스"),
            startDate: confStart,
            endDate: confEnd,
            color: "#007AFF",
            hoursPerDay: 9.0
        )
        addEvent(conference)

        AppLog.schedule.notice("✅ [ViewModel] 샘플 데이터 5개 추가 완료")

        // 데이터 새로고침 트리거
        dataRefreshTrigger = UUID()
    }

    /// 전부 지운다. 개별 삭제와 같은 순서다 — **iCloud 를 먼저 비우고, 그 다음 이 기기.**
    /// 저쪽을 못 비우면 이쪽도 건드리지 않는다.
    @discardableResult
    func deleteAllEvents() async -> Result<Void, Error> {
        AppLog.schedule.notice("🗑️ [ViewModel] 모든 이벤트 삭제 시작")
        guard let context = modelContext else {
            AppLog.schedule.warning("⚠️ [ViewModel] deleteAllEvents 실패: modelContext가 nil")
            return .failure(EventDeletionError.noStore)
        }

        let events = fetchEvents()
        let eventCount = events.count
        AppLog.schedule.debug("📊 [ViewModel] 삭제할 이벤트: \(eventCount)개")

        let plan = deletionPlan(for: events)
        guard plan.isAllowed else {
            AppLog.schedule.error("⛔️ [ViewModel] iCloud 에 닿지 못해 전체 삭제를 멈춘다")
            return .failure(EventDeletionError.cloudUnreachable)
        }

        if case .bothSides = plan {
            do {
                try await CloudKitManager.shared.deleteAllEvents()
            } catch {
                AppLog.schedule.error("❌ [ViewModel] CloudKit 전체 삭제 실패, 로컬도 두고 멈춘다: \(error.localizedDescription, privacy: .public)")
                return .failure(error)
            }
        }

        await RainbowBridge.shared.willDelete(events)
        for event in events { context.delete(event) }

        do {
            try context.save()
            AppLog.schedule.notice("✅ [ViewModel] 모든 이벤트(\(eventCount)개) 삭제 완료")
        } catch {
            AppLog.schedule.error("❌ [ViewModel] 이벤트 삭제 실패: \(String(describing: error), privacy: .public)")
            return .failure(error)
        }

        // 데이터 새로고침 트리거
        dataRefreshTrigger = UUID()
        return .success(())
    }
}
