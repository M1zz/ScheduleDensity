//
//  UsageReporting.swift
//
//  **기본으로 보내고, 끄면 안 보낸다.**
//
//  예전에는 켜야만 나갔다(기본 꺼짐). 그랬더니 App Store 첫 다운로드 392건에 허브에
//  잡히는 설치가 거의 없어서, 이 앱이 어떻게 쓰이는지를 아무것도 알 수 없었다
//  (2026-09-26). 그래서 기본을 켬으로 바꾸고, 통계 화면의 스위치로 끌 수 있게 둔다.
//  끄면 네트워크로 한 바이트도 안 나간다.
//
//  ⚠️ 예전에 **직접 끈** 사람은 그대로 꺼져 있다. 저장된 값이 없는(한 번도 안 만진)
//     설치만 켬으로 읽는다 — 본인이 고른 것을 앱이 뒤집지 않는다.
//
//  ⚠️ 나가는 것은 두 가지다 — `UsageStats.metrics` 의 **숫자**, 그리고 페이월에서
//     벌어진 일을 가리키는 **앱이 미리 정해 둔 낱말** 한 줄 (→ UsageAnalytics.swift).
//     할 일 제목도, 일정 이름도, 분류 이름도, 날짜도 안 나간다.
//     결제 쪽에서 나가는 것은 **"이 설치가 Pro 를 샀는가" 0/1 한 비트뿐**이다
//     (→ `entitlementMetrics`). 결제 수단·영수증·금액은 앱이 아예 모른다.
//     설치를 가리키는 값은 기기·계정과 무관한 무작위 UUID 이고, 앱을 지우면 사라진다
//     (→ LeeoUsageReporter.installID).
//
//  ⚠️ 이 파일을 고쳐 무언가를 더 보내게 될 때는 **docs/privacy.html 도 같이 고친다.**
//     앱이 하는 일과 써 붙인 말이 어긋나면 그건 심사 문제 이전에 거짓말이다.
//

import Foundation
import LeeoKit

enum UsageReporting {

    private static let enabledKey = "usage.reportingEnabled"
    private static let askedKey = "usage.reportingAsked"

    private static var defaults: UserDefaults { .standard }

    /// 개발자에게도 보낼 것인가. **기본은 켬이다.** 끈 사람만 false 가 저장돼 있다.
    static var isEnabled: Bool {
        get { defaults.object(forKey: enabledKey) == nil ? true : defaults.bool(forKey: enabledKey) }
        set {
            defaults.set(newValue, forKey: enabledKey)
            defaults.set(true, forKey: askedKey)
            // 안 보내기로 했으면 들고 있을 이유도 없다. 적어 둔 날짜까지 버린다.
            if !newValue { UsageDiary.forgetEverything() }
        }
    }

    /// 지금 보내도 되는가 — 사람이 켜 두었고(**동의**), 원격으로 막아 두지도 않았다.
    /// ⚠️ 원격 스위치는 사람의 선택을 바꾸지 않는다. 꺼져 있는 동안 안 보낼 뿐, 스위치 값은 그대로다.
    static var canSend: Bool { isEnabled && RainbowFlag.usageReporting.isOn && !LaunchEnvironment.isUITesting }

    /// 한 번이라도 스위치를 만진 적이 있는가.
    static var hasAnswered: Bool { defaults.bool(forKey: askedKey) }

    /// **이 앱을 연 날** — 하루 한 건. 허브의 DAU · 잔존 · "며칠 왔나"는 그날 이벤트가
    /// 하나라도 있었는지로 세서, 이게 없으면 페이월 같은 드문 일이 있던 날만 잡힌다.
    /// 이름은 다른 앱과 같은 `app_open` 이어야 허브가 알아본다.
    static func logOpenIfAllowed(_ now: Date = Date()) {
        guard canSend else { return }
        let key = "usage.lastOpenSent"
        let today = Calendar.current.startOfDay(for: now)
        if let last = defaults.object(forKey: key) as? Date,
           Calendar.current.startOfDay(for: last) >= today { return }
        defaults.set(now, forKey: key)
        LeeoUsageReporter(spec: ScheduleDensityAppSpec.self).logEventInBackground("app_open")
    }

    /// 앱을 켤 때. 켜 두었으면 스냅샷을 갱신한다.
    /// 보내는 간격은 LeeoUsageReporter 가 12시간으로 막아 두어 매번 나가지 않는다.
    static func reportIfAllowed(_ stats: UsageStats) {
        guard canSend else { return }
        var metrics = stats.metrics
        metrics.merge(entitlementMetrics()) { _, new in new }
        LeeoUsageReporter(spec: ScheduleDensityAppSpec.self)
            .reportInBackground(metrics: metrics)
    }

    /// 이 설치가 Pro 를 샀는가.
    ///
    /// 허브(FeedbackHubViewer)가 유료·무료 고객을 가르는 근거다. 규약 이름은
    /// `flag.isPaid` 이고, 이 앱은 결제 말고 열리는 길이 없으므로 접근 권한도 같은
    /// 값이다 — 그래서 한 비트만 보낸다(`flag.isComped`·`flag.isTrial` 은 이 앱에
    /// 해당 제도가 없어서 안 보낸다. 없는 것을 0 으로 보내면 "체험자가 0명"이 되어
    /// 제도가 없다는 사실과 구분되지 않는다).
    ///
    /// **영수증을 아직 안 물어봤을 때는 한 줄도 안 보낸다. 0 과 다른 말이기 때문이다:**
    ///
    /// - 영수증을 아직 안 물어봤을 때(`cachedTier == nil`). 한 번 늦은 조회가
    ///   산 사람을 무료로 만들면 안 된다. `ProEntitlement.cachedTier` 가
    ///   세 상태인 까닭이 그것이다. 허브는 안 온 값을 0 이 아니라 **모름**으로 센다.
    ///
    /// ⚠️ 나가는 것은 0/1 한 비트뿐이다. 결제 수단·영수증·금액은 앱이 아예 모르고,
    ///    `docs/privacy.html` 6항이 그렇게 적혀 있다. 여기서 더 보내게 되면 그 글도
    ///    같이 고친다.
    private static func entitlementMetrics() -> [String: Double] {
        // 구독 사다리를 켜기 전에도 옛 한 번 결제 상품은 판다(→ ProEntitlement.productIDs).
        // 살 수 있으니 0 은 '안 샀다'가 맞다.
        guard let tier = ProEntitlement.cachedTier else { return [:] }
        return ["flag.isPaid": tier > .free ? 1 : 0]
    }

    /// 드물게 일어나는 큰 행동 하나. 고빈도 동작에는 쓰지 않는다 —
    /// 줄마다 레코드를 하나씩 만들면 그건 통계가 아니라 감시다.
    static func logIfAllowed(_ event: String) {
        guard canSend else { return }
        LeeoUsageReporter(spec: ScheduleDensityAppSpec.self).logEventInBackground(event)
    }
}
