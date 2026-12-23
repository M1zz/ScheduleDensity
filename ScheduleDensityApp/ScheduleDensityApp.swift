//
//  ScheduleDensityApp.swift
//  ScheduleDensityApp
//
//  Created by Claude on 2025-03-01.
//

import SwiftUI
import SwiftData
import UserNotifications
import AppIntents
import CloudKit
import LeeoKit
import WidgetKit

// MARK: - CloudKit 공유 초대 수락 연결
// SwiftUI 라이프사이클에서는 씬 델리게이트의 userDidAcceptCloudKitShareWith로
// 초대 수락 콜백이 들어오므로, 델리게이트 클래스를 직접 지정해 연결한다.

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let config = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        config.delegateClass = SceneDelegate.self
        return config
    }
}

final class SceneDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(_ windowScene: UIWindowScene,
                     userDidAcceptCloudKitShareWith cloudKitShareMetadata: CKShare.Metadata) {
        Self.routeShareAccept(cloudKitShareMetadata)
    }

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
               options connectionOptions: UIScene.ConnectionOptions) {
        // 앱이 꺼진 상태에서 초대 링크로 실행된 경우.
        if let metadata = connectionOptions.cloudKitShareMetadata {
            Self.routeShareAccept(metadata)
        }
    }

    /// 초대받은 공유의 존 이름에 따라 알맞은 스토어로 수락을 보낸다.
    /// (일정 공유와 할 일 공유가 같은 CloudKit 컨테이너를 쓰기 때문.)
    private static func routeShareAccept(_ metadata: CKShare.Metadata) {
        let zoneName = metadata.share.recordID.zoneID.zoneName
        Task {
            switch zoneName {
            case ScheduleShareStore.zoneName:
                await ScheduleShareStore.shared.accept(metadata)
            case FamilyShareStore.zoneName:
                await FamilyShareStore.shared.accept(metadata)
            default:
                await ScheduleShareStore.shared.accept(metadata)
            }
        }
    }
}

/// 여러 뷰에서 함께 쓰는 UserDefaults 키 모음. 문자열 오타로 설정이 어긋나는 것을 막는다.
enum AppSettingsKey {
    /// 공유 탭 노출 여부. 기본값은 false(숨김)이며 설정에서 켤 수 있다.
    static let showShareTab = "showShareTab"
    /// 무지개 화면 첫 진입 온보딩을 이미 봤는지. 한 번만 뜬다(설정에서 다시 볼 수 있다).
    static let hasSeenRainbowOnboarding = "hasSeenRainbowOnboarding"
    /// 할 일 쪼개는 법 안내를 이미 봤는지. 단계가 없는 할 일에 처음 들어갈 때 한 번 뜬다.
    static let hasSeenSplitOnboarding = "hasSeenSplitOnboarding"
    /// 번개(‘바로 하면 되는 일’) 안내를 이미 봤는지. 할 일이 한 줄이라도 생기면 한 번 뜬다.
    static let hasSeenBoltOnboarding = "hasSeenBoltOnboarding"
    /// 마지막으로 본 "새로 생긴 것"의 버전 (→ WhatsNewView.swift).
    static let lastSeenWhatsNewVersion = "lastSeenWhatsNewVersion"
}

/// 켤 때마다 같은 자리에서 죽는 일을 알아채고 다음 실행을 **세이프 모드**로 연다 (LeeoCrashLoopGuard).
///
/// 세이프 모드에서 건너뛰는 것은 **뜨는 데 꼭 필요하지 않은 일**뿐이다 — 맥과 맞추기(RainbowBridge),
/// 공유로 받은 할 일 들이기, 위젯·제어센터 새로 그리기, 사용 통계. 스토어를 여는 것과
/// 할 일 안전망(TodoArchive · VaultMonitor)은 그대로 돈다: 데이터를 지키는 쪽은 끄지 않는다.
/// 세이프 모드로 무사히 뜨면 다음 실행은 평소대로 연다.
enum LaunchSafety {
    static let launchGuard = LeeoCrashLoopGuard(name: "app", defaults: .standard)

    /// 이번 실행이 세이프 모드인가. 처음 읽는 순간 한 번만 판정한다(앱 init 에서 읽는다).
    static let isSafeMode: Bool = {
        let safe = launchGuard.beginLaunch()
        if safe {
            AppLog.launch.error("🛟 [Launch] 연달아 끝나지 못해 세이프 모드로 연다 — 곁다리 시작 작업을 건너뛴다")
        }
        return safe
    }()
}

/// 루트 TabView의 탭. 위젯 딥링크가 특정 탭을 열 수 있도록 태그를 붙인다.
enum AppTab: Hashable {
    case rainbow, day, share, todo
}

/// 할 일 스토어가 지금 **어디에** 쓰고 있는지.
/// CloudKit이 안 붙으면 조용히 로컬 전용으로 떨어지는데, 그 사실이 화면 어디에도 없으면
/// "맥이랑 할 일이 다른데?"의 원인을 찾을 길이 없다. 설정 > 동기화 진단이 이 값을 읽는다.
enum TodoStoreMode: String {
    case cloud
    case localOnly
    case memory

    /// 화면에 서는 글자. ⚠️ 예전에는 rawValue 가 곧 한국어 문장이었는데,
    /// 그러면 번역할 자리가 없다 — 값과 글자를 갈라 둔다.
    var label: String {
        switch self {
        case .cloud:     return String(localized: "iCloud 동기화 중")
        case .localOnly: return String(localized: "이 기기에만 저장 중")
        case .memory:    return String(localized: "임시 저장 (앱을 끄면 사라짐)")
        }
    }
}

enum CloudDiagnostics {
    static var todoStoreMode: TodoStoreMode = .cloud
    static var todoStoreError: String?
    /// 설정 화면이 할 일 개수를 세려고 들여다보는 자리.
    static var todoContainer: ModelContainer?
}

/// 앱의 시작점. 화면을 세우기 전에 아랍어의 숫자 · 달력부터 맞춘다 (→ ArabicLocale.swift).
@main
enum AppLaunch {
    static func main() {
        ArabicLocale.applyIfNeeded()
        ScheduleDensityApp.main()
    }
}

struct ScheduleDensityApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(AppSettingsKey.showShareTab) private var showShareTab = false
    /// 곁다리 다섯을 열었는가 (→ ProEntitlement.swift).
    @State private var purchases: PurchaseManager
    @State private var selectedTab: AppTab = .todo
    /// '하루' 탭이 보고 있는 날. 무지개에서 날짜를 누르면 여기를 바꾸고 그 탭으로 넘긴다.
    @State private var dayTabDate = Calendar.current.startOfDay(for: Date())
    /// 잠긴 위젯을 눌러 들어왔나. 그 자리에서 페이월을 낸다.
    @State private var widgetPaywall = false
    /// 타이머 위젯을 눌러 들어왔다 (→ TimerWidget.swift).
    @State private var timerSheet = false
    /// 업데이트 뒤 처음 열었을 때 "새로 생긴 것" (→ WhatsNewView.swift).
    @State private var showWhatsNew = false
    /// 구독 중인 사람에게 6개월째와 갱신 7일 전에 한 번씩 서는 '구독 졸업' 평생가 (→ LeeoGraduation).
    @State private var graduationSheet = false
    /// 일정(무지개) 뷰모델은 앱이 들고 있는다. 할 일 화면에서 데드라인을 정하면
    /// 이 뷰모델을 통해 무지개에 줄이 그어지므로, 무지개 탭을 안 열어도 살아 있어야 한다.
    @State private var schedule: ScheduleViewModel
    /// 설정 ▸ 앞으로 만들 기능 ▸ 새 디자인 미리 써 보기. 꺼져 있으면 지금 화면(mainTabs) 그대로다.
    @AppStorage(LeeoPreview.key("design.new")) private var newDesign = false
    /// '하루' 탭은 없다. 날짜를 누르면 하루 화면이 시트로 뜬다.
    @State private var daySheet = false
    /// 무지개도 탭이 아니라 시트다 — 할 일 화면의 무지개 단추로 연다.
    @State private var rainbowSheet = false
    /// 무지개 시트 위에서 날짜를 눌렀다 — 하루를 그 위에 한 겹 더 띄운다.
    @State private var dayOverRainbow = false
    /// 처음 온 사람이 어디까지 왔는가 (→ FirstRunStart.swift). init 에서 한 번 정한다.
    @AppStorage(FirstRunStage.storageKey) private var firstRunStage = FirstRunStage.full.rawValue

    init() {
        // 백업 금고는 무엇보다 먼저 — 예약된 복원을 저장소 · 설정이 열리기 전에 적용하고, 업데이트 직후면
        // 직전 상태를 떠 둔다. 그래서 설정을 읽는 것들과 두 스토어는 저장 프로퍼티 초기값이 아니라 여기서 이 뒤에 만든다.
        LeeoVault.start(ScheduleDensityAppSpec.self)
        _purchases = State(initialValue: PurchaseManager.shared)
        _schedule = State(initialValue: ScheduleViewModel())
        sharedModelContainer = Self.openEventContainer()
        // Siri 인텐트가 같은 일정 저장소를 읽게 한다 (→ Utilities/DensityIntents.swift)
        let events = sharedModelContainer
        AppDependencyManager.shared.add(dependency: events)
        // 일요일 저녁 다음 주 미리 보기가 같은 일정을 읽고, 누르면 무지개를 연다 (→ Services/ComebackReminder.swift).
        ComebackReminder.container = events
        UNUserNotificationCenter.current().delegate = ComebackReminderDelegate.shared
        // 계획이 바뀌면 일정 시작 알림을 다시 건다 (→ Services/EventStartReminder.swift).
        EventStartReminder.start(changes: .weekBlocksPlanDidChange) { WeekBlocksStore.shared.timedPlans() }
        todoContainer = Self.openTodoContainer()
        // 할 일도 Siri · Spotlight 가 같은 저장소를 읽게 한다
        let todos = todoContainer
        AppDependencyManager.shared.add(dependency: TodoStore(container: todos))

        _ = LaunchSafety.isSafeMode
        LeeoEngagement.shared.registerLaunch()
        #if DEBUG
        // `LeeoKit.bootstrap` 을 쓰지 않으므로(아래 주석) 그 안에서 돌던 DEBUG 계약 감사도 여기서 직접 돌린다.
        // 단위 시험(ScheduleDensityAppTests)은 같은 감사의 오류가 0인지 따로 지킨다.
        LeeoPreflight.report(ScheduleDensityAppSpec.self)
        #endif
        // 새로 설치한 사람이 어디까지 와 보는지 (→ RainbowFunnel.swift). 처음 연 기기에서만 남는다.
        RainbowFunnel.noteLaunch(isFirstLaunch: LeeoEngagement.shared.launchCount <= 1)
        // 원격 킬스위치 값을 받아 둔다. 읽는 쪽은 캐시만 보므로 뜨는 속도에 영향이 없다 (→ RainbowFlags.swift).
        RainbowRemoteFlags.refresh()
        // 페이월·피드백 이벤트가 나갈 창구를 연다. 등록 안 하면 LeeoKit 은 조용히
        // 아무 데도 안 보내므로(no-op), 계약에 싱크를 적어 두는 것만으로는 안 켜진다.
        //
        // ⚠️ `LeeoKit.bootstrap(_:)` 을 쓰지 않는다. 그 한 줄은 크래시 진단(MetricKit)과
        //    사용현황 스냅샷까지 **동의와 무관하게** 켜 버린다. 이 앱은 "켜야만 나간다"고
        //    써 붙였으므로(→ docs/privacy.html 6항), 싱크만 손으로 등록한다.
        LeeoAnalyticsCenter.register(ScheduleDensityAppSpec.self)
        // 할 일 화면의 조언은 전부 TipKit으로 낸다 (→ TodoTips.swift).
        TodoTips.configure()
        // 동기화 엔진이 남기는 말을 받아 적기 시작한다 (→ CloudSyncLog.swift).
        // 스토어를 열기 **전에** 걸어야 준비(setup) 결과를 놓치지 않는다.
        CloudSyncLog.shared.start()
        decideFirstRunStage()
    }

    /// 처음 온 사람이면 튜토리얼부터, 아니면 모든 기능으로. **한 번만** 정한다 (→ FirstRunGate).
    private func decideFirstRunStage() {
        let defaults = UserDefaults.standard
        let stored = defaults.string(forKey: FirstRunStage.storageKey)
        guard stored == nil else { return }
        let usedBefore = defaults.bool(forKey: AppSettingsKey.hasSeenRainbowOnboarding)
            || defaults.bool(forKey: AppSettingsKey.hasSeenBoltOnboarding)
            || defaults.bool(forKey: AppSettingsKey.hasSeenSplitOnboarding)
            || defaults.string(forKey: AppSettingsKey.lastSeenWhatsNewVersion) != nil
        // 스토어에 든 것도 본다. 실행 횟수를 세기 전 버전부터 쓰던 사람을 처음 온 사람으로 잘못 보지 않게.
        let todos = (try? ModelContext(todoContainer).fetchCount(FetchDescriptor<BacklogItem>())) ?? 0
        let events = (try? ModelContext(sharedModelContainer).fetchCount(FetchDescriptor<Event>())) ?? 0
        let stage = FirstRunGate.decide(storedStage: stored,
                                        launchCount: LeeoEngagement.shared.launchCount,
                                        hasUsedBefore: usedBefore,
                                        hasData: todos + events > 0)
        defaults.set(stage.rawValue, forKey: FirstRunStage.storageKey)
        AppLog.launch.notice("👋 [FirstRun] \(stage.rawValue, privacy: .public)")
    }

    private var stage: FirstRunStage { FirstRunStage(rawValue: firstRunStage) ?? .full }

    /// 집중 모드를 끝내고 모든 기능을 연다. 할 일 탭에 그대로 머문다 — 보던 것을 잃지 않게.
    private func unlockAllFeatures() {
        guard stage != .full else { return }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
            firstRunStage = FirstRunStage.full.rawValue
        }
        AppLog.ui.notice("🔓 [FirstRun] 모든 기능을 열었다")
    }

    let sharedModelContainer: ModelContainer

    private static func openEventContainer() -> ModelContainer {
        // 시험이 띄운 실행은 메모리 안에서만 (→ LaunchEnvironment).
        if LaunchEnvironment.isUITesting {
            let memory = ModelConfiguration(schema: Schema([Event.self]),
                                            isStoredInMemoryOnly: true,
                                            cloudKitDatabase: .none)
            if let container = try? ModelContainer(for: Event.self, configurations: memory) { return container }
        }
        // 이 기기에만 있는 일정(Event) 스토어. iCloud 사본이 없는 유일본이라 열기 **전에** 통째로 떠 둔다
        // (→ DataVault.swift). 아래 복구 갈래가 새 파일을 만들기 전의 바이트가 남는다.
        let support = URL.applicationSupportDirectory
        for (name, label) in [("default.store", "events"), ("ScheduleDensity_v2.store", "events-v2")] {
            let base = support.appending(path: name).path
            DataVault.copyStoreFilesBeforeOpen(["", "-wal", "-shm"].map { URL(fileURLWithPath: base + $0) },
                                               label: label)
        }
        // 1단계: 기존 데이터베이스 로드 시도 (하위 호환성)
        // ⚠️ cloudKitDatabase: .none 을 명시한다. 앱에 CloudKit 컨테이너(WeekBlocks 연동용)가
        //    추가되면 기본값 .automatic 이 Event 스토어까지 CloudKit을 켜려다 실패한다
        //    (Event는 기본값 없는 비옵셔널 속성 보유 → CloudKit 비호환). Event는 로컬 전용 유지.
        do {
            // ⚠️ groupContainer: .none 을 반드시 명시한다.
            //    App Group entitlement(할 일 위젯용)가 붙으면 SwiftData 기본 저장 위치가
            //    앱 샌드박스 → App Group 컨테이너로 바뀐다. 그러면 이미 배포된 사용자의
            //    default.store를 못 찾고 빈 스토어를 새로 만들어 일정이 전부 사라진 것처럼 보인다.
            //    (Event는 로컬 전용이라 CloudKit에서 복구되지도 않는다.)
            let config = ModelConfiguration(schema: Schema([Event.self]),
                                            groupContainer: .none,
                                            cloudKitDatabase: .none)
            let container = try ModelContainer(for: Event.self, configurations: config)
            AppLog.launch.notice("✅ [Migration] Using existing database successfully (local-only)")
            return container
        } catch {
            AppLog.launch.warning("⚠️ [Migration] Failed to load existing database: \(String(describing: error), privacy: .public)")
            AppLog.launch.debug("🔄 [Migration] Attempting to recover data...")

            // 2단계: 기존 데이터 복구 시도
            let fileManager = FileManager.default
            let appSupportURL = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!

            // 기존 DB 위치들
            let possibleOldLocations = [
                appSupportURL.appendingPathComponent("default.store"),
                URL.documentsDirectory.appendingPathComponent("ScheduleDensity.store"),
                URL.documentsDirectory.appendingPathComponent("default.store")
            ]

            var recoveredEvents: [Event] = []

            // 기존 DB에서 데이터 읽기 시도
            for oldLocation in possibleOldLocations {
                guard fileManager.fileExists(atPath: oldLocation.path) else { continue }

                AppLog.launch.notice("🔍 [Migration] Found old database at: \(oldLocation)")

                do {
                    // 기존 DB를 읽기 전용으로 열기
                    let oldConfig = ModelConfiguration(
                        schema: Schema([Event.self]),
                        url: oldLocation,
                        cloudKitDatabase: .none
                    )
                    let oldContainer = try ModelContainer(for: Event.self, configurations: oldConfig)
                    let context = ModelContext(oldContainer)

                    let descriptor = FetchDescriptor<Event>()
                    let events = try context.fetch(descriptor)

                    if !events.isEmpty {
                        AppLog.launch.notice("📚 [Migration] Found \(events.count) events in old database")
                        // 데이터 복사 (새 인스턴스 생성)
                        for event in events {
                            let newEvent = Event(
                                title: event.title,
                                startDate: event.startDate,
                                endDate: event.endDate,
                                color: event.color,
                                hoursPerDay: event.hoursPerDay,
                                selectedWeekdays: event.selectedWeekdays,
                                cloudKitRecordName: event.cloudKitRecordName,
                                importance: event.importance,
                                isInfinite: event.isInfinite
                            )
                            recoveredEvents.append(newEvent)
                        }
                        AppLog.launch.notice("✅ [Migration] Recovered \(recoveredEvents.count) events with importance field")
                        break // 성공하면 중단
                    }
                } catch {
                    AppLog.launch.warning("⚠️ [Migration] Could not read from \(oldLocation): \(String(describing: error), privacy: .public)")
                    continue
                }
            }

            // 3단계: 새로운 DB 생성
            do {
                let newConfig = ModelConfiguration(
                    schema: Schema([Event.self]),
                    url: appSupportURL.appendingPathComponent("ScheduleDensity_v2.store"),
                    cloudKitDatabase: .none
                )

                let newContainer = try ModelContainer(for: Event.self, configurations: newConfig)
                AppLog.launch.notice("✅ [Migration] Created new database at: \(newConfig.url)")

                // 복구된 데이터 저장
                if !recoveredEvents.isEmpty {
                    let context = ModelContext(newContainer)
                    for event in recoveredEvents {
                        context.insert(event)
                    }
                    try? context.save()
                    AppLog.launch.notice("💾 [Migration] Successfully migrated \(recoveredEvents.count) events to new database")
                } else {
                    AppLog.launch.notice("ℹ️ [Migration] No events to migrate - starting fresh")
                }

                return newContainer

            } catch {
                AppLog.launch.error("❌ [Migration] Failed to create new database: \(String(describing: error), privacy: .public)")

                // 4단계: 최후의 수단 - 임시 위치에 새 DB
                do {
                    let tempURL = FileManager.default.temporaryDirectory
                        .appendingPathComponent("ScheduleDensity_emergency_\(UUID().uuidString).store")

                    let emergencyConfig = ModelConfiguration(
                        schema: Schema([Event.self]),
                        url: tempURL,
                        cloudKitDatabase: .none
                    )

                    let emergencyContainer = try ModelContainer(for: Event.self, configurations: emergencyConfig)
                    AppLog.launch.warning("⚠️ [Migration] Using emergency temporary database")
                    StoreFallback.isActive = true   // 임시 파일은 다음 실행에 남지 않는다 — 사용자에게 알린다

                    // 복구된 데이터라도 저장
                    if !recoveredEvents.isEmpty {
                        let context = ModelContext(emergencyContainer)
                        for event in recoveredEvents {
                            context.insert(event)
                        }
                        try? context.save()
                        AppLog.launch.notice("💾 [Migration] Saved \(recoveredEvents.count) events to emergency database")
                    }

                    return emergencyContainer

                } catch {
                    // 5단계: 정말 최후 - 인메모리 (사용자에게 알린다)
                    let memoryContainer = StoreFallback.memoryContainer(schema: Schema([Event.self]), after: error)
                    AppLog.launch.error("❌ [Migration] Using in-memory database (data will not persist)")

                    // 복구된 데이터라도 로드
                    if !recoveredEvents.isEmpty {
                        let context = ModelContext(memoryContainer)
                        for event in recoveredEvents {
                            context.insert(event)
                        }
                        try? context.save()
                        AppLog.launch.notice("💾 [Migration] Loaded \(recoveredEvents.count) events to memory")
                    }

                    return memoryContainer
                }
            }
        }
    }

    /// 할 일 화면이 쓰는 컨테이너 — **미러와 같은 하나의 스토어**다.
    ///
    /// ⚠️ 예전에는 할 일만 별도 CloudKit 스토어(WeekBlocksTodos)로 열었다. 그런데 미러
    ///    (WeekBlocksMirror)와 같은 컨테이너의 같은 private DB를 함께 미러링하는 구성이라,
    ///    Core Data가 지원하지 않는 모양이었다. 미러만 오가고 **할 일은 양방향으로 한 톨도
    ///    안 건너왔다** — 맥에는 1개, 아이폰에는 4개가 각자 쌓여 있었다.
    ///    이제 스토어는 한 채고, 그 한 채를 WeekBlocksStore가 세운다.
    ///    (→ WeekBlocksStore.sharedContainer, Event 스토어와는 여전히 별개다)
    let todoContainer: ModelContainer

    private static func openTodoContainer() -> ModelContainer {
        // iOS 샌드박스에는 Application Support 디렉터리가 없을 수 있어 먼저 만들어 둔다.
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)

        // 할 일 스토어를 여는 시간 — 앱이 뜨는 길에서 가장 무거운 한 걸음이다.
        if let shared = AppLog.measure("OpenTodoStore", { WeekBlocksStore.sharedContainer }) {
            CloudDiagnostics.todoContainer = shared
            // 연 **직후**, 어떤 화면이 무엇을 정리하기도 전에 지난번 마지막 벌과 견준다 (→ VaultMonitor.swift).
            // 시험이 띄운 빈 스토어를 금고가 '다 사라졌다'로 읽거나 한 벌로 떠 두지 않게.
            if !LaunchEnvironment.isUITesting {
                MainActor.assumeIsolated { VaultMonitor.shared.start(container: shared) }
            }
            return shared
        }
        // 여기까지 오면 로컬 전용도 실패한 것이다. 할 일을 못 적는 것보다는
        // 이번 실행 동안만이라도 남는 편이 낫다.
        AppLog.launch.warning("⚠️ [Todo] 스토어를 못 열었다 — 메모리 전용으로 뜬다")
        CloudDiagnostics.todoStoreMode = .memory
        let memory = ModelConfiguration(schema: WeekBlocksStore.schema, isStoredInMemoryOnly: true)
        let container = try! ModelContainer(for: WeekBlocksStore.schema, configurations: [memory])
        CloudDiagnostics.todoContainer = container
        return container
    }

    // MARK: - 첫 화면

    /// 처음 온 사람은 할 일 화면 하나, 그다음부터는 탭 (→ FirstRunStart.swift).
    /// ⚠️ `body` 에서 떼어 둔다. 탭 · 시트 · 할 일이 한 식이면 타입 검사가 한 덩어리로 1초 넘게 걸렸다.
    private var rootContent: some View {
        ZStack {
            if stage == .full {
                // 넓은 아이패드도 펼친 아이폰 듀오처럼 탭마다 두 쪽 (→ Views/FoldPanes.swift)
                WidePadPanes {
                    mainTabs
                }
            } else {
                // 처음 온 사람: 탭 막대 없이 할 일 화면 하나 (→ FirstRunStart.swift).
                TodoView()
                    .modelContainer(todoContainer)
                    .environment(\.focusStart, FocusStart(unlock: unlockAllFeatures))
                    .transition(.opacity)
            }
        }
    }

    /// **첫 화면은 할 일 목록 하나다.** 탭이 없다.
    ///
    /// 상태를 보는 그림(무지개 · 하루)은 늘 떠 있지 않고, 사람이 원할 때(할 일 화면의 무지개 단추)나
    /// 정하는 순간(새 할 일의 볼륨 제안 → VolumeSuggestionCard)에만 나온다. 위젯 · 알림 · 딥링크가
    /// 무지개나 하루를 열라고 하면(`selectedTab`) 시트로 띄우고 할 일로 돌아온다.
    /// 공유 탭을 켠 사람만 할 일 · 공유 두 탭이다.
    /// 아이폰 듀오를 펴면 할 일 옆에 오른쪽 판이 선다 (→ Views/FoldPanes.swift).
    @ViewBuilder
    private var mainTabs: some View {
        let showsShare = showShareTab && purchases.allows(.scheduleShare)
        Group {
            if showsShare {
                TabView(selection: $selectedTab) {
                    todoPane
                        .tabItem { Label("할 일", systemImage: "checklist") }
                        .tag(AppTab.todo)
                    FoldSplitView {
                        ScheduleShareView().timerBar()
                    } result: {
                        DayTab(viewModel: schedule, date: $dayTabDate)
                            .environment(\.foldLayout, .single)
                    }
                    .foldTabBarRoom()
                    .tabItem { Label("공유", systemImage: "person.2.circle") }
                    .tag(AppTab.share)
                }
                .foldTabBar(items: AppTab.foldTabItems(showsShare: true).filter { $0.value != .rainbow },
                            selected: selectedTab) { selectedTab = $0 }
            } else {
                todoPane
            }
        }
        // 다음 주 미리 보기 알림을 눌렀다 — 무지개를 연다.
        .onChange(of: ComebackRouter.shared.opensRainbow, initial: true) { _, opens in
            guard opens else { return }
            ComebackRouter.shared.opensRainbow = false
            selectedTab = .rainbow
        }
        // 일정 시작 알림을 눌렀다 — 그 일정이 서 있는 하루를 연다.
        .onChange(of: ComebackRouter.shared.opensDay, initial: true) { _, opens in
            guard opens else { return }
            ComebackRouter.shared.opensDay = false
            selectedTab = .day
        }
        .onChange(of: selectedTab, initial: true) { _, tab in
            switch tab {
            case .rainbow:
                selectedTab = .todo
                rainbowSheet = true
            case .day:
                selectedTab = .todo
                if rainbowSheet { dayOverRainbow = true } else { daySheet = true }
            case .todo:
                // 무지개 안에서 할 일로 가자고 했다(할 일 묶음 줄) — 시트를 걷는다.
                rainbowSheet = false
            case .share:
                break
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .openRainbowRequested)) { _ in
            rainbowSheet = true
        }
        .sheet(isPresented: $rainbowSheet) {
            rainbowScreen
                .sheet(isPresented: $dayOverRainbow) {
                    DayTab(viewModel: schedule, date: $dayTabDate)
                        .presentationDragIndicator(.visible)
                }
        }
        .sheet(isPresented: $daySheet) {
            DayTab(viewModel: schedule, date: $dayTabDate)
                .presentationDragIndicator(.visible)
        }
        .transition(.opacity)
    }

    /// 할 일 목록. 펴면 오른쪽 판에 고른 할 일의 결과가 선다.
    private var todoPane: some View {
        FoldSplitView {
            // 목록 ↔ 타임라인 두 모드 (→ TodayModesView). 타임라인에서는 할 일이 알약으로 줄어 아래 한 줄로 선다.
            TodayModesView(schedule: schedule) {
                TodoView().timerBar()
            }
        } result: {
            FoldTodoResultPane(schedule: schedule)
        }
        .modelContainer(todoContainer)
        .foldTabBarRoom()
    }

    /// 무지개 단추로 여는 시트. 새 디자인 미리보기를 켠 사람은 새 무지개.
    @ViewBuilder
    private var rainbowScreen: some View {
        if newDesign {
            OpenSeatsRainbowView(viewModel: schedule) { date in
                dayTabDate = date
                dayOverRainbow = true
            }
            .presentationDragIndicator(.visible)
        } else {
            ContentView(viewModel: schedule)
                .presentationDragIndicator(.visible)
        }
    }

    /// 첫 화면 위에 뜨는 것들: 튜토리얼 · 시트 · 페이월 · 복구 물음.
    /// 생명주기(`.task` · 알림 · 딥링크)는 `body` 에 둔다. 한 사슬이면 타입 검사가 1초 걸렸다.
    private var presentedRoot: some View {
        rootContent
        .fullScreenCover(isPresented: Binding(
            get: { stage == .tutorial },
            // ⚠️ 닫힘을 여기서 '봤다'로 적지 않는다. 다른 창이 같이 뜨려다 시스템이 덮개를 걷어도
            //    이 setter 가 불려서, 한 번도 못 본 사람이 튜토리얼을 영영 건너뛰었다.
            //    넘어가는 길은 튜토리얼의 두 단추(다음 끝 · 건너뛰기)뿐이다.
            set: { _ in })
        ) {
            WelcomeTutorialView { startWriting in
                // 허브 품질 탭의 온보딩 칸. 맥과 같은 이름(onboarding_finished)으로 남긴다.
                // 튜토리얼은 처음 온 사람에게 한 번만 뜬다 (→ FirstRunGate).
                LeeoAnalyticsCenter.track(.custom(name: startWriting ? "onboarding_finished" : "onboarding_skipped", parameters: [:]))
                firstRunStage = FirstRunStage.focus.rawValue
                // 닫히고 나서 빈 줄을 연다. 할 일 화면이 받아 첫 줄에 커서를 둔다 (→ QuickTodoBridge).
                if startWriting {
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(450))
                        QuickTodoBridge.requestAdd()
                    }
                }
            }
        }
        // 위젯 · 딥링크로 다른 탭이 불렸다 — 이미 쓰고 있는 사람이다. 집중 모드를 끝낸다.
        .onChange(of: selectedTab) { _, tab in
            if tab != .todo, stage != .full { unlockAllFeatures() }
        }
        .onChange(of: timerSheet) { _, open in
            if open, stage != .full { unlockAllFeatures() }
        }
        // 창 크기로 접힘을 재서 아래로 흘린다. 시트 · 알림창도 접힌 선을 비킨다 (LeeoKit Fold).
        .foldAware()
        // DEBUG 에서 `-reviewShot <선물 상품>` 으로 켜면 앱 화면 대신 인앱 상품 심사 이미지 장면을 그린다 (→ ReviewShot.swift).
        .reviewShotOverlay()
        // 사람이 지우지 않았는데 없어진 것이 있으면 되살릴지 묻는다 (→ VaultMonitor.swift).
        .vaultRecoveryPrompt()
        // 알림을 드릴지 묻는 두 물음은 **앱에 한 번만** 선다 (→ TimerView.swift).
        .timerNotifyAsk()
        .paywall(for: .widget, isPresented: $widgetPaywall)
        // 타이머 위젯을 눌렀을 때 뜨는 시트. 탭마다 선 줄이 아니라 루트에 하나만 둔다.
        .sheet(isPresented: $timerSheet) {
            TimerSheet(slot: ScheduleClockStore.shared.current())
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $showWhatsNew) {
            WhatsNewView()
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $graduationSheet) {
            LeeoGraduationOfferView(graduate: purchases.product(ProEntitlement.graduateID)) {
                await purchases.refresh()
            }
            // 실제로 보인 때를 적는다. 다른 시트에 밀려 못 뜬 판은 세지 않는다.
            .onAppear { purchases.markGraduationOffered() }
            .presentationDragIndicator(.visible)
        }
    }

    var body: some Scene {
        WindowGroup {
            presentedRoot
            // App Store 이벤트 링크(<번들 ID>://paywall)로 열리면 요금제를 띄운다 (LeeoKit).
            .leeoPaywallLink { PaywallView() }
            // 첫 화면이 섰다. 몇 초 버티면 이번 실행은 무사히 뜬 것으로 적는다 (→ LaunchSafety).
            .task {
                LaunchSafety.launchGuard.markLaunchSucceededAfterSurvivalDelay()
                // 지난번에 못 뜬 횟수는 사용 통계를 켜 둔 사람에게서만 허브로 간다.
                if UsageReporting.canSend {
                    await LaunchSafety.launchGuard.reportIncompleteLaunches(
                        to: LeeoUsageReporter(spec: ScheduleDensityAppSpec.self))
                }
            }
            .task { await presentWhatsNewIfNeeded() }
            #if DEBUG
            .task {
                IPadScreenshotDemo.seed(events: sharedModelContainer.mainContext, todos: todoContainer.mainContext)
                if IPadScreenshotDemo.startsOnRainbow { selectedTab = .rainbow }
                SeatDemo.seed(events: sharedModelContainer.mainContext, todos: todoContainer.mainContext)
                if SeatDemo.startsOnRainbow { selectedTab = .rainbow }
            }
            #endif
            .leeoSatisfactionCheck(ScheduleDensityAppSpec.self)
            // 유료가 되면 콘페티, 모든 사용자가 한 번은 감사를 받는다 (LeeoKit 3.46).
            .leeoCelebrations(appName: ScheduleDensityAppSpec.displayName)
            // 개발자가 보낸 의견에 답장하면, 앱이 앞으로 올 때 답장을 시트로 보여 준다 (LeeoKit).
            .leeoFeedbackReplyNotice(ScheduleDensityAppSpec.self)
            // 화면의 다른 데를 톡 치면 키보드가 내려간다 (→ KeyboardDismiss.swift).
            .task { KeyboardDismissOnTap.install() }
            // UI 시험 동안에는 LeeoKit 의 아래쪽 카드(Siri 문구 · 새 버전)가 뜨지 않게 프롬프트 자리를 잡아 둔다.
            // 카드가 화면을 덮으면 접근성 점검이 앱 화면이 아니라 그 반투명 카드의 대비를 잰다. 본 것으로 치지는 않는다.
            .task { if LaunchEnvironment.isUITesting { _ = LeeoPromptStage.shared.begin("uitest", .notice) } }
            // 할 일 ↔ 무지개를 잇는 다리에 양쪽 스토어를 넘긴다 (→ TodoEventBridge.swift).
            .task {
                schedule.setModelContext(sharedModelContainer.mainContext)
                // 무지개를 미리 세어 둔다 — 단추를 누르면 '로딩 중' 없이 곧바로 선다.
                // 켜는 순간과 겹치지 않게 첫 화면이 선 뒤에.
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { schedule.prewarmRainbow() }
                TodoEventBridge.shared.attach(schedule: schedule)
                TodoEventBridge.shared.attach(todoContainer: todoContainer)
                TodoEventBridge.shared.attach(eventContainer: sharedModelContainer)
                // 세이프 모드에서는 맥과 맞추지 않는다 — 양쪽 스토어를 고치는 자동 경로라 죽은 자리일 수 있다.
                // 시험이 띄운 실행도 같다 — 다리의 장부는 디스크에 있어, 빈 스토어와 맞추면 진짜 장부가 어긋난다.
                guard !LaunchSafety.isSafeMode, !LaunchEnvironment.isUITesting else { return }
                // 무지개 일정을 맥과 함께 쓰는 사본과 맞춘다 (→ RainbowBridge.swift).
                RainbowBridge.shared.attach(eventContainer: sharedModelContainer, sharedContainer: todoContainer)
                // 무지개 탭을 한 번도 안 열어도 위젯은 채워져 있어야 한다.
                RainbowWidgetSync.refresh(from: schedule)
            }
            // 다른 앱에서 공유한 할 일 받기. 공유 익스텐션은 SwiftData에 직접 못 쓰고
            // App Group에 쌓아만 두므로, 앱이 켜질 때마다 그 상자를 비운다.
            .task { if !LaunchSafety.isSafeMode { intakeSharedTodos() } }
            // 무지개가 닫혀 있는 동안 일정이 바뀌면(제안 받아들이기 · 맥에서 온 변경) 조용히 다시 세어 둔다.
            // 저장이 몰려 와도 한 번만. 바뀐 게 없으면 지문만 보고 곧바로 돌아온다 (→ ScheduleViewModel).
            .onReceive(NotificationCenter.default.publisher(for: ModelContext.didSave)
                        .debounce(for: .seconds(1), scheduler: DispatchQueue.main)) { _ in
                if !rainbowSheet { schedule.prewarmRainbow() }
            }
            // 앱을 연 날을 적고, 끄지 않았으면 그 숫자를 허브에 갱신한다.
            // **끈 사람에게서는 한 바이트도 안 나간다** (→ UsageReporting.swift).
            .task {
                UsageDiary.markToday()
                guard UsageReporting.canSend, !LaunchSafety.isSafeMode else { return }
                UsageReporting.logOpenIfAllowed()
                let context = todoContainer.mainContext
                let todos = (try? context.fetch(FetchDescriptor<BacklogItem>())) ?? []
                let categories = (try? context.fetch(FetchDescriptor<BacklogCategory>())) ?? []
                UsageReporting.reportIfAllowed(
                    UsageStats.make(todos: todos,
                                    categories: categories,
                                    engagement: (LeeoEngagement.shared.launchCount,
                                                 LeeoEngagement.shared.daysSinceInstall)))
            }
            // 할 일을 스토어 밖에 한 벌 더 떠 둔다 (→ TodoArchive.swift).
            // 스토어가 빈 채로 열렸으면 떠 둔 것으로 되돌린다 — 이 기기에만 있는
            // 유일본이라 스토어가 한 번 비면 되찾을 데가 없다.
            .task {
                // 시험의 빈 스토어에 진짜 할 일을 되살리지도, 시험이 적은 줄로 안전망을 덮지도 않는다.
                guard !LaunchEnvironment.isUITesting else { return }
                await TodoArchive.restoreIfStoreIsEmpty(todoContainer.mainContext)
                TodoArchive.write(from: todoContainer.mainContext)
            }
            // 제어센터에서 '할 일 적기'를 눌렀다면 그 탭으로 내려 준다.
            // **플래그는 여기서 거두지 않는다** — 빈 줄을 여는 쪽이 거둔다(→ TodoView).
            // 여기서 같이 거두면 어느 쪽이 먼저 도착했는지에 따라 줄이 열리다 말다 한다.
            .task {
                if QuickTodoBridge.hasPendingAdd { selectedTab = .todo }
                if !LaunchSafety.isSafeMode { reloadControls() }
            }
            .onReceive(NotificationCenter.default.publisher(for: .quickTodoAddRequested)) { _ in
                selectedTab = .todo
            }
            .onReceive(NotificationCenter.default.publisher(for: .openTodoTabRequested)) { _ in
                selectedTab = .todo
            }
            .onReceive(NotificationCenter.default.publisher(for: .openDayTabRequested)) { note in
                if let date = note.object as? Date { dayTabDate = date }
                // 무지개가 시트라 펼친 화면에도 하루를 세울 오른쪽 판이 없다 — 어디서나 시트로 띄운다.
                selectedTab = .day
            }
            // 열림/잠김의 근거는 App Store 영수증 **하나뿐이다.** App Group에 적어 둔 한 줄은
            // 위젯이 읽으라고 둔 거울이라, 켤 때마다 여기서 다시 확인해 덮어쓴다.
            .task {
                await PurchaseManager.shared.refresh()
                offerGraduationIfDue()
            }
            // 맥과 아이폰은 서로 가진 것을 **다** 보여 준다(합집합). 동기화는 무료라 결제와
            // 상관없이, 잠겨 있던 때 닫힌 채 찍힌 이 기기의 줄을 켤 때마다 연다 (→ TodoSharing.swift).
            // 비어 있으면 아무 일도 안 하므로 켤 때마다 불러도 된다.
            .task { TodoSharing.openMyItems(in: todoContainer.mainContext) }
            .task { await TodoLibrary.reindex(todoContainer) }
            // Siri · Spotlight 에서 할 일을 눌렀다 — 그 탭으로 (상세는 TodoView 가 연다).
            .onChange(of: TodoRouter.shared.token) { _, token in
                if token != nil { selectedTab = .todo }
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background, !LaunchEnvironment.isUITesting {
                    Task { await TodoLibrary.reindex(todoContainer) }
                    // 쓰던 것을 안전망에 반영해 둔다. 다음에 스토어가 비어도 여기까지는 남는다.
                    TodoArchive.write(from: todoContainer.mainContext)
                    // 모든 것을 한 벌 — 같은 내용이면 금고가 알아서 건너뛴다 (→ DataVault.swift).
                    VaultMonitor.shared.snapshotNow(reason: "background")
                    // 다음 주 미리 보기를 지금 일정으로 다시 셈한다.
                    ComebackReminder.refresh()
                    EventStartReminder.refresh()
                }
                if phase == .active {
                    // 며칠 켜 둔 채 돌아온 날도 '연 날'이다 (→ UsageReporting.logOpenIfAllowed).
                    UsageDiary.markToday()
                    UsageReporting.logOpenIfAllowed()
                    if QuickTodoBridge.hasPendingAdd { selectedTab = .todo }
                    intakeSharedTodos()
                    // 맥에서 넘어온 변경도 위젯에 반영한다.
                    RainbowWidgetSync.refresh(from: schedule)
                    // 다른 기기에서 사거나 환불했을 수 있다.
                    Task {
                        await PurchaseManager.shared.refresh()
                        offerGraduationIfDue()
                    }
                }
            }
            .onOpenURL { url in
                // 홈·잠금 화면 위젯 탭 → 그 위젯이 보여주던 탭 열기.
                guard url.scheme == TodoWidgetBridge.deepLink.scheme else { return }
                // 잠긴 위젯을 누른 사람. 무지개 탭 위에 페이월을 바로 낸다.
                if url.host == ProEntitlement.paywallDeepLink.host {
                    selectedTab = .rainbow
                    widgetPaywall = true
                    return
                }
                switch url.host {
                case TodoWidgetBridge.deepLink.host:    selectedTab = .todo
                // 번개 위젯. 조각만 보는 자리가 아직 없어 '할 일' 탭에 내린다 —
                // 표시해 둔 조각은 그 목록 맨 위 칸에 이미 모여 있다.
                case TodoWidgetBridge.fragmentDeepLink.host: selectedTab = .todo
                case RainbowWidgetBridge.deepLink.host: selectedTab = .rainbow
                // 타이머 위젯. 탭은 그대로 두고 타이머 시트를 연다.
                case TimerWidgetBridge.deepLink.host:   timerSheet = true
                default: break
                }
            }
        }
        .modelContainer(sharedModelContainer)
    }

    /// 구독 졸업을 제안할 때면 한 번 띄운다. 다른 시트가 떠 있으면 다음에 연 때로 미룬다.
    @MainActor
    private func offerGraduationIfDue() {
        guard purchases.graduationIsDue, !showWhatsNew, !timerSheet, !widgetPaywall else { return }
        graduationSheet = true
    }

    /// 쓰던 사람이 업데이트하고 처음 열었으면 "새로 생긴 것"을 한 번 띄운다.
    /// 처음 온 사람에게는 띄우지 않고 본 것으로만 적는다 (→ WhatsNewGate).
    @MainActor
    private func presentWhatsNewIfNeeded() async {
        guard !LaunchSafety.isSafeMode else { return }
        #if DEBUG
        if IPadScreenshotDemo.isOn || SeatDemo.isOn { return }   // 스크린샷에 안내 창이 덮이지 않게
        #endif
        let defaults = UserDefaults.standard
        let decision = WhatsNewGate.decide(
            launchCount: LeeoEngagement.shared.launchCount,
            hasUsedBefore: defaults.bool(forKey: AppSettingsKey.hasSeenRainbowOnboarding)
                || defaults.bool(forKey: AppSettingsKey.hasSeenBoltOnboarding)
                || defaults.bool(forKey: AppSettingsKey.hasSeenSplitOnboarding),
            lastSeenVersion: defaults.string(forKey: AppSettingsKey.lastSeenWhatsNewVersion))
        switch decision {
        case .nothing:
            return
        case .markSeenSilently:
            defaults.set(WhatsNewContent.version, forKey: AppSettingsKey.lastSeenWhatsNewVersion)
        case .show:
            // 첫 화면이 자리를 잡은 뒤에 띄운다. 뜨자마자 덮으면 무슨 앱이 열렸는지도 모른다.
            try? await Task.sleep(for: .seconds(1.2))
            guard !timerSheet, !widgetPaywall else { return }
            defaults.set(WhatsNewContent.version, forKey: AppSettingsKey.lastSeenWhatsNewVersion)
            showWhatsNew = true
            AppLog.ui.notice("🎉 [WhatsNew] \(WhatsNewContent.version, privacy: .public) 안내")
        }
    }

    /// 이미 추가해 둔 제어센터 버튼이 죽은 채 남지 않게 켤 때마다 다시 등록한다.
    /// 업데이트로 인텐트가 바뀌면 시스템이 옛 등록 정보를 캐시해서, 눌러도 아무 일이
    /// 없는 버튼이 홈 화면 한켠에 남는다 (→ QuickTodoControl.swift).
    private func reloadControls() {
        if #available(iOS 18.0, *) {
            ControlCenter.shared.reloadAllControls()
        }
    }

    /// 공유로 받아둔 할 일을 실제 줄로 만들고, 생겼으면 '할 일' 탭을 열어 보여준다.
    /// 공유할 때 앱이 뜨지는 않으므로, 다음에 앱을 열었을 때 그 결과가 바로 보이는 게 맞다.
    private func intakeSharedTodos() {
        guard !LaunchEnvironment.isUITesting else { return }   // 받아 둔 진짜 할 일을 메모리 스토어로 비워 버리지 않게.
        let added = TodoShareIntake.drain(into: todoContainer.mainContext)
        if added > 0 { selectedTab = .todo }
    }
}

// MARK: - 저장소를 못 연 날
//
// 원래 저장소를 못 열면 이번 실행만 메모리에서 연다. 디스크의 기록은 건드리지 않는다.
// 예전에는 아무 말 없이 넘어가서, 사용자는 저장되는 줄 알고 계속 적었다 — 이제는 알린다.

enum StoreFallback {
    /// 이번 실행이 임시(메모리) 저장소로 열렸는가
    static var isActive = false

    static func memoryContainer(schema: Schema, after error: Error) -> ModelContainer {
        isActive = true
        AppLog.launch.trace("⚠️ 저장소를 열지 못해 이번 실행은 메모리에서 엽니다: \(error)")
        do {
            return try ModelContainer(
                for: schema,
                configurations: ModelConfiguration(schema: schema, isStoredInMemoryOnly: true, cloudKitDatabase: .none)
            )
        } catch {
            // 메모리 저장소마저 안 되는 건 스키마 자체가 잘못된 것 — 개발 중에 바로 드러난다
            fatalError("메모리 저장소도 열지 못함: \(error)")
        }
    }
}

extension View {
    /// 임시 저장소로 열렸으면 한 번 알린다. 앱의 맨 바깥 화면에 붙인다.
    func storeFallbackNotice() -> some View {
        modifier(StoreFallbackNotice())
    }
}

private struct StoreFallbackNotice: ViewModifier {
    @State private var isPresented = StoreFallback.isActive

    func body(content: Content) -> some View {
        content.alert("기록을 열지 못했어요", isPresented: $isPresented) {
        } message: {
            Text("저장된 기록은 지워지지 않았어요. 다만 지금 적는 내용은 저장되지 않으니, 앱을 껐다 켜 보세요.")
        }
    }
}
