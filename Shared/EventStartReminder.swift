import CoreData  // NSPersistentStoreRemoteChange (다른 기기에서 온 계획 변경)
import SwiftData
import SwiftUI
import UserNotifications

/// 시각을 정해 둔 계획이 시작하기 몇 분 전에 울리는 알림 — 기기 안에서만 예약한다(서버 없음). 무료 기능이라 요금제 게이트가 없다.
///
/// 울리는 것은 **사람이 시각을 정한 계획**뿐이다. 매일 도는 루틴(수면 · 회사)과 앱이 자리를 짐작한 것은 안 울린다.
/// 아이폰과 맥이 이 파일 하나를 함께 쓴다 — 같은 규칙, 같은 선택지, 같은 문구. 켜고 끄는 것은 기기마다 따로다.
/// 앱을 안 열어도 이어지도록 가까운 것부터 한꺼번에 걸어 두고, 계획이 바뀔 때마다 통째로 다시 건다.
enum EventStartReminder {
    /// 시작 몇 분 전인가. 0이면 끈 것이다.
    static let minutesKey = "eventStart.minutes"
    static let choices = [5, 10, 15, 30, 60]
    static let idPrefix = "eventStart."
    /// iOS는 앱 하나에 예약을 64개까지만 받는다. 타이머와 일요일 미리 보기의 자리를 남긴다.
    static let limit = 50

    struct Plan: Equatable {
        var title: String
        var start: Date
    }

    /// 그 주 월요일 · 요일(월=0) · 시각(9.5 = 9시 30분) → 실제 시각.
    static func startDate(weekStart: Date, day: Int, hour: Double, calendar: Calendar = .current) -> Date? {
        let minutes = Int((hour * 60).rounded())
        guard let date = calendar.date(byAdding: .day, value: day, to: weekStart) else { return nil }
        return calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: date)
    }

    /// 아직 울릴 때가 안 지난 것을 가까운 순서로.
    static func upcoming(_ plans: [Plan], minutes: Int, now: Date) -> [(plan: Plan, fire: Date)] {
        plans.map { (plan: $0, fire: $0.start.addingTimeInterval(-Double(minutes) * 60)) }
            .filter { $0.fire > now }
            .sorted { $0.fire < $1.fire }
            .prefix(limit).map { $0 }
    }

    /// 시각을 정해 둔 계획 전부. 회사 같은 루틴 안에 넣은 것도 든다.
    /// 종일 · 시각 미정 · 이미 돌아본 것은 뺀다. `skipping`은 그 앱만 아는 뺄 것(아이폰의 묵은 캘린더 사본).
    @MainActor static func plans(in context: ModelContext, skipping: (PlanBlock) -> Bool = { _ in false }) -> [Plan] {
        let blocks = (try? context.fetch(
            FetchDescriptor<PlanBlock>(predicate: #Predicate { $0.startHour >= 0 && $0.reviewStatusRaw == nil }))) ?? []
        return blocks.filter { TodoSharing.isVisible($0) && !skipping($0) }.compactMap { block in
            startDate(weekStart: block.weekStartDate, day: block.dayRaw, hour: block.startHour)
                .map { Plan(title: block.title, start: $0) }
        }
    }

    /// 지금 계획을 읽는 길. 스토어가 앱마다 달라 켤 때 받아 둔다 (→ start).
    @MainActor private static var readPlans: () -> [Plan] = { [] }

    /// 걸어 둔 것을 지우고, 켜져 있으면 지금 계획으로 다시 건다.
    @MainActor static func refresh() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: (0..<limit).map { idPrefix + "\($0)" })
        let minutes = UserDefaults.standard.integer(forKey: minutesKey)
        guard minutes > 0 else { return }

        for (n, item) in upcoming(readPlans(), minutes: minutes, now: .now).enumerated() {
            let content = UNMutableNotificationContent()
            content.title = item.plan.title
            content.body = String(localized: "\(item.plan.start.formatted(date: .omitted, time: .shortened))에 시작")
            content.sound = .default
            content.interruptionLevel = .timeSensitive
            let when = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: item.fire)
            center.add(UNNotificationRequest(identifier: idPrefix + "\(n)", content: content,
                                             trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false)))
        }
    }

    // MARK: 계획이 바뀌면 다시 건다

    @MainActor private static var pending: Task<Void, Never>?

    /// 앱이 켜질 때 한 번. 이 기기에서 옮긴 것(`changes`)과 다른 기기에서 내려온 것을 모두 듣는다.
    @MainActor static func start(changes: Notification.Name, plans: @escaping () -> [Plan]) {
        readPlans = plans
        for name in [changes, .NSPersistentStoreRemoteChange] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { refreshSoon() }
            }
        }
    }

    /// 동기화 신호는 한꺼번에 쏟아진다. 잠잠해지면 한 번만 다시 건다.
    @MainActor private static func refreshSoon() {
        guard UserDefaults.standard.integer(forKey: minutesKey) > 0 else { return }
        pending?.cancel()
        pending = Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            refresh()
        }
    }
}

/// 설정의 한 줄. 처음 켤 때 권한을 묻고, 막혀 있으면 설정 앱으로 가는 한 줄을 보인다.
struct EventStartReminderRow: View {
    @AppStorage(EventStartReminder.minutesKey) private var minutes = 0
    @State private var denied = false
    @Environment(\.openURL) private var openURL

    private static var settingsURL: URL? {
        #if os(macOS)
        URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension")
        #else
        URL(string: UIApplication.openSettingsURLString)
        #endif
    }

    var body: some View {
        Picker("일정 시작 알림", selection: $minutes) {
            Text("끄기").tag(0)
            ForEach(EventStartReminder.choices, id: \.self) { Text("\($0)분 전").tag($0) }
        }
        .onChange(of: minutes) { _, chosen in
            guard chosen > 0 else { return EventStartReminder.refresh() }
            Task {
                let granted = (try? await UNUserNotificationCenter.current()
                    .requestAuthorization(options: [.alert, .sound])) ?? false
                denied = !granted
                if !granted { minutes = 0 }
                EventStartReminder.refresh()
            }
        }
        .task {
            let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
            denied = minutes > 0 && status == .denied
        }
        if denied {
            Button("알림이 꺼져 있어요. 설정에서 켜 주세요.") {
                if let url = Self.settingsURL { openURL(url) }
            }
        }
    }
}
