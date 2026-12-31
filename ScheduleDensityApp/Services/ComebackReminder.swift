import SwiftUI
import SwiftData
import UserNotifications

/// 일요일 저녁, 다가오는 한 주를 미리 보여 주는 알림 — 기기 안에서만 예약한다(서버 없음). 무료 기능이라 요금제 게이트가 없다.
/// 본문은 그 주(다음 날부터 7일)의 실제 일정: 몇 개, 모두 몇 시간, 가장 빽빽한 날. 비어 있으면 비었다고 말한다.
/// 주마다 내용이 달라 앞으로 4번의 일요일을 하나씩 예약하고, 앱이 뒤로 갈 때 · 설정이 바뀔 때 다시 셈한다.
/// 누르면 무지개(주간 밀도)가 열린다.
enum ComebackReminder {
    static let onKey = "comeback.on"
    /// 자정부터 센 분.
    static let timeKey = "comeback.minutes"
    static let defaultMinutes = 20 * 60
    static let weeks = 4
    static let idPrefix = "comeback.sunday."
    /// 일정을 읽을 저장소. 앱이 켜질 때 넣는다.
    @MainActor static var container: ModelContainer?

    /// 한 주 미리보기.
    struct Preview: Equatable {
        var count: Int
        var hours: Double
        /// 가장 빽빽한 날과 그날 시간. 일정이 없으면 nil.
        var busiest: (day: Date, hours: Double)?

        static func == (a: Preview, b: Preview) -> Bool {
            a.count == b.count && a.hours == b.hours && a.busiest?.day == b.busiest?.day && a.busiest?.hours == b.busiest?.hours
        }
    }

    /// 다음에 울릴 일요일 그 시각.
    static func nextFire(after now: Date, minutes: Int, calendar: Calendar = .current) -> Date? {
        calendar.nextDate(after: now, matching: DateComponents(hour: minutes / 60, minute: minutes % 60, weekday: 1),
                          matchingPolicy: .nextTime)
    }

    /// `sunday` 다음 날부터 7일 동안의 일정.
    static func preview(after sunday: Date, events: [(occurs: (Date) -> Bool, hours: Double)],
                        calendar: Calendar = .current) -> Preview {
        let start = calendar.startOfDay(for: sunday)
        var used = Set<Int>()
        var total = 0.0
        var busiest: (day: Date, hours: Double)?
        for offset in 1...7 {
            guard let day = calendar.date(byAdding: .day, value: offset, to: start) else { continue }
            var hours = 0.0
            for (i, event) in events.enumerated() where event.occurs(day) {
                used.insert(i)
                hours += event.hours
            }
            total += hours
            if hours > (busiest?.hours ?? 0) { busiest = (day, hours) }
        }
        return Preview(count: used.count, hours: total, busiest: busiest)
    }

    /// 켜져 있으면 앞으로 4번의 일요일을 다시 채우고, 꺼져 있으면 지운다.
    @MainActor static func refresh() {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: (0..<weeks).map { idPrefix + "\($0)" })
        let defaults = UserDefaults.standard
        guard defaults.bool(forKey: onKey), let container else { return }
        let minutes = defaults.object(forKey: timeKey) as? Int ?? defaultMinutes
        let stored = (try? ModelContext(container).fetch(FetchDescriptor<Event>())) ?? []
        let events = stored.map { event in (occurs: { (day: Date) in event.occursOn(date: day) }, hours: event.hoursPerDay) }
        guard var fire = nextFire(after: .now, minutes: minutes) else { return }

        let calendar = Calendar.current
        for n in 0..<weeks {
            let week = preview(after: fire, events: events, calendar: calendar)
            let content = UNMutableNotificationContent()
            content.title = String(localized: "다음 주 미리 보기")
            if let busiest = week.busiest {
                let total = week.hours.formatted(.number.precision(.fractionLength(0...1)))
                let peak = busiest.hours.formatted(.number.precision(.fractionLength(0...1)))
                let weekday = busiest.day.formatted(.dateTime.weekday(.wide))
                content.body = String(localized: "모두 \(total)시간이에요. 가장 빽빽한 날은 \(weekday)(\(peak)시간).")
            } else {
                content.body = String(localized: "다음 주는 아직 비어 있어요. 하고 싶은 일부터 칠해 보세요.")
            }
            content.sound = .default
            let when = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: fire)
            center.add(UNNotificationRequest(identifier: idPrefix + "\(n)", content: content,
                                             trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: false)))
            guard let next = calendar.date(byAdding: .day, value: 7, to: fire) else { return }
            fire = next
        }
    }
}

/// 알림을 누르면 미리보기는 무지개를, 일정 시작 알림은 하루를 연다.
/// 앱이 앞에 있어도 이 둘은 배너로 보인다(타이머 알림은 그대로).
@MainActor @Observable
final class ComebackRouter {
    static let shared = ComebackRouter()
    var opensRainbow = false
    var opensDay = false
}

final class ComebackReminderDelegate: NSObject, UNUserNotificationCenterDelegate, @unchecked Sendable {
    static let shared = ComebackReminderDelegate()

    /// `@MainActor` 가 없으면 끝났다는 답이 메인 밖에서 나가 UIKit 이 앱을 멈춘다(알림을 누르면 꺼짐).
    @MainActor
    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let id = response.notification.request.identifier
        await MainActor.run {
            if id.hasPrefix(ComebackReminder.idPrefix) { ComebackRouter.shared.opensRainbow = true }
            if id.hasPrefix(EventStartReminder.idPrefix) { ComebackRouter.shared.opensDay = true }
        }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        let id = notification.request.identifier
        return id.hasPrefix(ComebackReminder.idPrefix) || id.hasPrefix(EventStartReminder.idPrefix) ? [.banner, .sound] : []
    }
}

/// 설정의 스위치 하나 + 시각. 처음 켤 때 권한을 묻고, 막혀 있으면 설정 앱으로 가는 한 줄을 보인다.
struct ComebackReminderRows: View {
    let title: LocalizedStringKey
    @AppStorage(ComebackReminder.onKey) private var on = false
    @AppStorage(ComebackReminder.timeKey) private var minutes = ComebackReminder.defaultMinutes
    @State private var denied = false

    var body: some View {
        Toggle(title, isOn: $on)
            .onChange(of: on) { _, isOn in
                guard isOn else { return ComebackReminder.refresh() }
                Task {
                    let granted = (try? await UNUserNotificationCenter.current()
                        .requestAuthorization(options: [.alert, .sound])) ?? false
                    denied = !granted
                    if !granted { on = false }
                    ComebackReminder.refresh()
                }
            }
            .task {
                let status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
                denied = on && status == .denied
            }
        if on {
            DatePicker("시간", selection: time, displayedComponents: .hourAndMinute)
        }
        if denied {
            Button("알림이 꺼져 있어요. 설정에서 켜 주세요.") {
                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
            }
            .font(.footnote)
        }
    }

    private var time: Binding<Date> {
        Binding {
            Calendar.current.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: .now) ?? .now
        } set: { date in
            let c = Calendar.current.dateComponents([.hour, .minute], from: date)
            minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
            ComebackReminder.refresh()
        }
    }
}
