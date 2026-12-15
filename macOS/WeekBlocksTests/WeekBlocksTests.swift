//
//  WeekBlocksTests.swift
//  WeekBlocksTests
//
//  핵심 로직의 단위 시험. 앱을 숙주로 띄우지만, 숙주는 창도 디스크 스토어도 세우지 않는다
//  (→ LaunchEnvironment.isUnitTestHost). 여기서는 순수 함수와 계약만 본다.
//

import XCTest
import LeeoKit
@testable import WeekBlocks

/// 독·파인더·런치패드에 뜨는 앱 이름.
///
/// 시스템은 **디스크의 폴더 이름이 CFBundleDisplayName 과 바이트까지 같을 때만** lproj 의 이름을 쓴다.
/// 스토어는 한글 폴더 이름을 자모로 풀어(NFD) 깔기 때문에, 이 값이 모아쓴 글자(NFC)면
/// 한국어가 아닌 모든 사람의 독에 '무지개 공방'이 뜬다 (2026-11-10 제보, 1.1.14 까지 그랬다).
/// 빌드 단계 '독에 뜨는 이름 맞추기'(→ scripts/decompose-display-name.py)가 빠지면 여기서 걸린다.
final class DockNameTests: XCTestCase {

    private var info: [String: Any] { Bundle.main.infoDictionary ?? [:] }

    func testDisplayNameIsDecomposedLikeTheInstalledFolder() throws {
        let name = try XCTUnwrap(info["CFBundleDisplayName"] as? String)
        XCTAssertEqual(Array(name.unicodeScalars), Array(name.decomposedStringWithCanonicalMapping.unicodeScalars),
                       "CFBundleDisplayName 이 NFD 가 아니다 — 스토어로 깔린 폴더 이름과 달라 독에 한글 이름이 뜬다")
        // 글자로는 폴더 이름과 같아야 한다. 다르면 정규화를 맞춰도 소용없다.
        let folder = Bundle.main.bundleURL.deletingPathExtension().lastPathComponent
        XCTAssertEqual(name.precomposedStringWithCanonicalMapping, folder.precomposedStringWithCanonicalMapping)
    }

    func testLocalizedNameSwitchIsOn() {
        XCTAssertEqual(info["LSHasLocalizedDisplayName"] as? Bool, true)
    }

    /// 번들에 든 언어마다 이름표가 있어야 한다. 하나라도 빠지면 그 언어는 폴더 이름(한글)으로 떨어진다.
    func testEveryLanguageCarriesAName() throws {
        let languages = Bundle.main.localizations.filter { $0 != "Base" }
        XCTAssertFalse(languages.isEmpty)
        for language in languages {
            let url = try XCTUnwrap(Bundle.main.url(forResource: "InfoPlist", withExtension: "strings",
                                                    subdirectory: nil, localization: language),
                                    "\(language).lproj 에 InfoPlist.strings 가 없다")
            let table = try XCTUnwrap(NSDictionary(contentsOf: url) as? [String: String])
            for key in ["CFBundleDisplayName", "CFBundleName"] {
                XCTAssertFalse((table[key] ?? "").isEmpty, "\(language): \(key) 가 비었다")
            }
            if language != "ko" {
                XCTAssertNotEqual(table["CFBundleDisplayName"]?.precomposedStringWithCanonicalMapping, "무지개 공방",
                                  "\(language): 한국어 이름이 그대로 들어 있다")
            }
        }
    }
}

final class WeekBlocksSpecTests: XCTestCase {

    /// 출시하면 안 되는 상태(파는데 페이월로 갈 길이 없음, https 아닌 정책 주소, 분석 싱크 없음 …)를 막는다.
    func testSpecIsReleasable() {
        let issues = LeeoPreflight.audit(WeekBlocksSpec.self)
        XCTAssertTrue(issues.isReleasable, issues.errors.map { "[\($0.code)] \($0.message)" }.joined(separator: "\n"))
    }

    /// 불러올 상품의 차례: Plus 연 → Plus 평생 → Pro 연 → Pro 평생, 그 뒤에 올리기 · 졸업.
    /// 판매를 멈춘 월 구독은 목록에 없다.
    func testPaywallOrder() {
        XCTAssertEqual(WeekBlocksSpec.saleProductIDs,
                       [WeekBlocksSpec.plusYearlyID, WeekBlocksSpec.plusLifetimeID,
                        WeekBlocksSpec.proYearlyID, WeekBlocksSpec.proLifetimeID,
                        WeekBlocksSpec.proUpgradeID, WeekBlocksSpec.proGraduateID])
        XCTAssertEqual(Set(WeekBlocksSpec.saleProductIDs).count, 6)
        XCTAssertFalse(WeekBlocksSpec.saleProductIDs.contains(WeekBlocksSpec.proMonthlyID))
    }

    /// 판매를 멈춘 월 구독을 가진 사람도 Pro 다. 권한 목록에서 빠지면 산 사람이 잠긴다.
    func testLegacyPurchaseStillUnlocksPro() {
        XCTAssertEqual(WeekBlocksSpec.tier(owned: [WeekBlocksSpec.proMonthlyID]), .pro)
    }

    /// **상품은 아이폰 '욕망의 무지개'와 같은 것이다** (한 레코드 · 유니버설 구매).
    /// 한 글자라도 어긋나면 아이폰에서 산 사람이 맥에서 잠긴다.
    func testProductIDsMatchIPhoneApp() {
        let prefix = "com.example.ScheduleDensityApp."
        XCTAssertEqual(WeekBlocksSpec.plusYearlyID, prefix + "plus.annual")
        XCTAssertEqual(WeekBlocksSpec.plusLifetimeID, prefix + "plus")
        XCTAssertEqual(WeekBlocksSpec.proYearlyID, prefix + "pro.annual")
        XCTAssertEqual(WeekBlocksSpec.proLifetimeID, prefix + "pro")
        XCTAssertEqual(WeekBlocksSpec.proUpgradeID, prefix + "pro.upgrade")
        XCTAssertEqual(WeekBlocksSpec.proGraduateID, prefix + "pro.graduate")
        XCTAssertEqual(WeekBlocksSpec.proMonthlyID, prefix + "pro.monthly")
    }

    /// **옛 맥앱(com.devkoan.…)에서 산 사람은 그 앱이 남긴 "mac" 표로 잇는다.** 그래서 내 플랫폼의 표도 친다.
    func testLegacyMacMarkStillUnlocks() {
        let now = Date()
        let oldMac = ProMark(platform: .mac, productID: "com.devkoan.ScheduleDensityApp.sync", validUntil: nil, tier: .pro)
        let iosPlus = ProMark(platform: .ios, productID: "a", validUntil: nil, tier: .plus)
        let expired = ProMark(platform: .mac, productID: "b", validUntil: now.addingTimeInterval(-60), tier: .pro)
        XCTAssertEqual(MacEntitlement.liveMarkTier([oldMac, iosPlus], now: now), .pro)
        XCTAssertEqual(MacEntitlement.liveMarkTier([iosPlus, expired], now: now), .plus)
        XCTAssertNil(MacEntitlement.liveMarkTier([expired], now: now))
    }

    /// 상품마다 여는 칸. 연 구독은 같은 칸의 평생과 같다.
    func testEachProductOpensItsTier() {
        XCTAssertEqual(WeekBlocksSpec.tier(owned: []), .free)
        XCTAssertEqual(WeekBlocksSpec.tier(owned: [WeekBlocksSpec.plusYearlyID]), .plus)
        XCTAssertEqual(WeekBlocksSpec.tier(owned: [WeekBlocksSpec.plusLifetimeID]), .plus)
        XCTAssertEqual(WeekBlocksSpec.tier(owned: [WeekBlocksSpec.proYearlyID]), .pro)
        XCTAssertEqual(WeekBlocksSpec.tier(owned: [WeekBlocksSpec.proLifetimeID]), .pro)
        // 졸업 상품은 Pro 평생이다.
        XCTAssertEqual(WeekBlocksSpec.tier(owned: [WeekBlocksSpec.proGraduateID]), .pro)
        // 상관없는 상품(패스 · 모르는 것)은 아무것도 열지 않는다.
        XCTAssertEqual(WeekBlocksSpec.tier(owned: ["com.example.ScheduleDensityApp.forever"]), .free)
    }

    /// Plus 평생에서 올리기를 사면 Pro, Plus 와 Pro 를 함께 가지면 높은 쪽.
    func testUpgradeAndMixedOwnership() {
        XCTAssertEqual(WeekBlocksSpec.tier(owned: [WeekBlocksSpec.plusLifetimeID, WeekBlocksSpec.proUpgradeID]), .pro)
        XCTAssertEqual(WeekBlocksSpec.tier(owned: [WeekBlocksSpec.plusLifetimeID, WeekBlocksSpec.proYearlyID]), .pro)
        XCTAssertTrue(WeekBlocksSpec.proLifetimeIDs.contains(WeekBlocksSpec.proUpgradeID))
        XCTAssertTrue(WeekBlocksSpec.proLifetimeIDs.contains(WeekBlocksSpec.proGraduateID))
    }

    /// 졸업 제안은 자동 갱신 구독에게만. 평생 상품은 구독 목록에 없다.
    func testSubscriptionIDs() {
        XCTAssertEqual(WeekBlocksSpec.subscriptionIDs,
                       [WeekBlocksSpec.plusYearlyID, WeekBlocksSpec.proYearlyID, WeekBlocksSpec.proMonthlyID])
    }

    /// 언제나 평생 패스는 가장 높은 칸(Pro)을 열고, 아이폰 표는 그 등급만큼 연다.
    func testPassAndCrossPlatformResolve() {
        XCTAssertEqual(MacTier.resolve(owned: [], crossPlatform: nil, foreverPass: true), .pro)
        XCTAssertEqual(MacTier.resolve(owned: [WeekBlocksSpec.plusYearlyID], crossPlatform: nil, foreverPass: true), .pro)
        XCTAssertEqual(MacTier.resolve(owned: [], crossPlatform: .plus, foreverPass: false), .plus)
        XCTAssertEqual(MacTier.resolve(owned: [], crossPlatform: .pro, foreverPass: false), .pro)
        XCTAssertEqual(MacTier.resolve(owned: [WeekBlocksSpec.plusLifetimeID], crossPlatform: .pro, foreverPass: false), .pro)
        XCTAssertEqual(MacTier.resolve(owned: [WeekBlocksSpec.proYearlyID], crossPlatform: .plus, foreverPass: false), .pro)
        XCTAssertEqual(MacTier.resolve(owned: [], crossPlatform: nil, foreverPass: false), .free)
    }

    /// 패스 상품은 앱의 권한 목록에 넣지 않는다. `LeeoForeverPass` 가 따로 판정한다.
    func testPassProductsAreNotAppEntitlements() {
        let pass = Set(LeeoForeverPassRule.productIDs(bundleID: "com.example.ScheduleDensityApp"))
        XCTAssertTrue(pass.isDisjoint(with: WeekBlocksSpec.proEntitlementIDs))
        XCTAssertTrue(pass.isDisjoint(with: WeekBlocksSpec.plusEntitlementIDs))
        XCTAssertTrue(pass.isDisjoint(with: Set(WeekBlocksSpec.saleProductIDs)))
        XCTAssertTrue(LeeoForeverPassRule.family.contains("com.example.ScheduleDensityApp"))
    }

    /// 원격 스위치 이름은 CloudKit 대시보드의 필드 이름이다. 바꾸면 이미 꺼 둔 스위치가 조용히 켜진다.
    func testRemoteFlagNamesAreStable() {
        XCTAssertEqual(WeekBlocksFlag.allCases.map(\.rawValue),
                       ["calendarExport", "calendarAutoImport", "scheduleSharing"])
    }

    /// 짝인 아이폰 앱이 함께 쓰는 앱 목록에서 맨 앞에 서야 한다.
    func testFamilyIdentity() {
        XCTAssertEqual(WeekBlocksSpec.familyID, "rainbow-mac")
        XCTAssertEqual(WeekBlocksSpec.familyFeatured.first, "rainbow-ios")
    }
}

final class WhatsNewAudienceTests: XCTestCase {

    func testFirstLaunchIsNewcomer() {
        XCTAssertEqual(WhatsNewAudience.resolve(launchCount: 1, lastSeenVersion: nil), .newcomer)
        XCTAssertEqual(WhatsNewAudience.resolve(launchCount: 0, lastSeenVersion: nil), .newcomer)
    }

    func testReturningUserSeesCurrentVersionOnce() {
        XCTAssertEqual(WhatsNewAudience.resolve(launchCount: 12, lastSeenVersion: nil, current: "1.1.13"),
                       .needsWhatsNew)
        XCTAssertEqual(WhatsNewAudience.resolve(launchCount: 12, lastSeenVersion: "1.1.12", current: "1.1.13"),
                       .needsWhatsNew)
        XCTAssertEqual(WhatsNewAudience.resolve(launchCount: 13, lastSeenVersion: "1.1.13", current: "1.1.13"),
                       .upToDate)
    }
}

final class ConcretenessCheckerTests: XCTestCase {

    func testConcreteBlockPasses() {
        let issues = ConcretenessChecker.validate(title: "Combine 학습",
                                                  successCriteria: "예제 3개를 직접 짜서 돌려 본다",
                                                  deliverable: "예제 저장소")
        XCTAssertTrue(issues.isEmpty, issues.map(\.message).joined(separator: "\n"))
    }

    func testEmptyFieldsAreReported() {
        XCTAssertEqual(ConcretenessChecker.validate(title: "", successCriteria: "", deliverable: "").count, 3)
    }

    func testVagueKoreanCriteriaFail() {
        let issues = ConcretenessChecker.validate(title: "영어 공부",
                                                  successCriteria: "열심히 단어를 외워 본다",
                                                  deliverable: "단어장 정리")
        XCTAssertEqual(issues.count, 1)
    }

    /// "잘"은 홀로 설 때만 모호하다 — "잘라"·"잘못" 같은 말까지 막으면 멀쩡한 기준이 떨어진다.
    func testStandaloneJalOnly() {
        XCTAssertEqual(ConcretenessChecker.validate(title: "원고 다듬기",
                                                    successCriteria: "원고를 잘 써서 넘긴다 오늘",
                                                    deliverable: "원고 파일").count, 1)
        XCTAssertTrue(ConcretenessChecker.validate(title: "원고 다듬기",
                                                   successCriteria: "잘못 쓴 문장 10개를 고친다",
                                                   deliverable: "원고 파일").isEmpty)
    }

    /// 영어 문장은 낱말 경계로 본다 — "some"이 "something"에 걸리면 안 된다.
    func testEnglishWordBoundaries() {
        XCTAssertTrue(ConcretenessChecker.validate(title: "Write report",
                                                   successCriteria: "Draft something with 3 sections",
                                                   deliverable: "report.pages").isEmpty)
        XCTAssertEqual(ConcretenessChecker.validate(title: "Write report",
                                                    successCriteria: "Work hard on the draft today",
                                                    deliverable: "report.pages").count, 1)
    }
}

final class FormattingTests: XCTestCase {

    /// 요일 칸의 짧은 길이 — 딱 떨어지면 소수점을 뗀다.
    func testShortHours() {
        XCTAssertEqual(shortHours(2), "2h")
        XCTAssertEqual(shortHours(1.5), "1.5h")
        XCTAssertEqual(shortHours(0.25), "0.3h")
    }
}

/// 두 무지개 앱이 함께 쓰는 표(→ ProMark.swift). 필드 이름 · 값은 아이폰 앱과 글자 하나까지 같아야 한다.
final class ProMarkTierTests: XCTestCase {

    func testTierRawValuesAreTheContract() {
        XCTAssertEqual(ProMarkTier.plus.rawValue, "plus")
        XCTAssertEqual(ProMarkTier.pro.rawValue, "pro")
        XCTAssertLessThan(ProMarkTier.plus, ProMarkTier.pro)
    }

    /// 등급이 없는 예전 기록은 Pro 로 읽는다.
    func testMissingTierReadsAsPro() {
        let old = ProMark(platform: .ios, productID: "x", validUntil: nil)
        old.tier = nil
        XCTAssertEqual(old.markTier, .pro)
        let plus = ProMark(platform: .ios, productID: "x", validUntil: nil, tier: .plus)
        XCTAssertEqual(plus.tier, "plus")
        XCTAssertEqual(plus.markTier, .plus)
    }

    /// 상대 표 중 살아 있는 가장 높은 등급. 내 표와 끝난 표는 치지 않는다.
    func testBestOtherTier() {
        let now = Date()
        let plus = ProMark(platform: .ios, productID: "a", validUntil: nil, tier: .plus)
        let expiredPro = ProMark(platform: .ios, productID: "b", validUntil: now.addingTimeInterval(-60), tier: .pro)
        let mine = ProMark(platform: .mac, productID: "c", validUntil: nil, tier: .pro)
        XCTAssertEqual(ProMarkStore.bestOtherTier([plus, expiredPro, mine], now: now), .plus)

        let livePro = ProMark(platform: .ios, productID: "d", validUntil: now.addingTimeInterval(3600), tier: .pro)
        XCTAssertEqual(ProMarkStore.bestOtherTier([plus, livePro], now: now), .pro)
        XCTAssertNil(ProMarkStore.bestOtherTier([mine, expiredPro], now: now))
    }

    func testMarkMapsToMacTier() {
        XCTAssertEqual(MacTier(ProMarkTier.plus), .plus)
        XCTAssertEqual(MacTier(ProMarkTier.pro), .pro)
        XCTAssertEqual(MacTier(nil), .free)
    }
}

// MARK: - 언제 하면 좋을까 · 일정 조정 제안 (→ TimeAdvisor.swift)

final class TimeAdvisorTests: XCTestCase {

    private func past(_ title: String, _ band: TimeBand, _ status: ReviewStatus, times: Int) -> [TimeAdvisor.Past] {
        Array(repeating: TimeAdvisor.Past(title: title, band: band, status: status), count: times)
    }

    /// 잠 23–07.
    private let sleep: [(Double, Double)] = [(0, 7), (23, 24)]

    func testKindIsGuessedFromTitle() {
        XCTAssertEqual(WorkKind.of(title: "보고서 초안 분석"), .focus)
        XCTAssertEqual(WorkKind.of(title: "헬스장 운동"), .exercise)
        XCTAssertEqual(WorkKind.of(title: "Team meeting"), .people)
        XCTAssertEqual(WorkKind.of(title: "장보기"), .errand)
        XCTAssertNil(WorkKind.of(title: "그것"))
        // 로마자는 낱말 앞머리로만 본다 — brunch 가 run 에 걸리면 안 된다.
        XCTAssertNil(WorkKind.of(title: "Brunch"))
    }

    func testAdviceFollowsKindWhenThereIsNoHistory() {
        let advice = TimeAdvisor.advice(title: "코딩", duration: 2, busy: sleep, history: [])
        XCTAssertEqual(advice.first?.band, .morning)
        XCTAssertEqual(advice.first?.startHour, 9)
        XCTAssertEqual(advice.first?.reason, .kind(.focus))
    }

    func testAdviceSaysNothingWithoutGround() {
        XCTAssertTrue(TimeAdvisor.advice(title: "그것", duration: 1, busy: sleep, history: []).isEmpty)
    }

    func testHistoryBeatsGeneralRule() {
        // 코딩을 아침에는 못 끝내고 저녁에는 끝내 온 사람.
        let history = past("코딩", .morning, .skipped, times: 4) + past("코딩", .evening, .done, times: 4)
        let advice = TimeAdvisor.advice(title: "코딩", duration: 1, busy: sleep, history: history)
        XCTAssertEqual(advice.first?.band, .evening)
        XCTAssertEqual(advice.first?.reason, .habit(band: .evening, done: 4, total: 4))
        // 못 끝내던 아침은 맨 뒤로 밀린다.
        XCTAssertEqual(advice.last?.band, .morning)
    }

    func testTwoSamplesAreNotAHabit() {
        let history = past("코딩", .evening, .done, times: 2)
        let advice = TimeAdvisor.advice(title: "코딩", duration: 1, busy: sleep, history: history)
        XCTAssertEqual(advice.first?.reason, .kind(.focus))
    }

    func testSlotAvoidsBusyAndPastHours() {
        // 9–12 가 찼으면 아침에 두 시간짜리는 07:00 에만 선다.
        XCTAssertEqual(TimeAdvisor.slot(in: .morning, duration: 2, busy: sleep + [(9, 12)]), 7)
        // 지금이 10:20 이면 10:30 부터.
        XCTAssertEqual(TimeAdvisor.slot(in: .morning, duration: 1, busy: sleep, notBefore: 10 + 20.0 / 60), 10.5)
        // 아침이 통째로 찼으면 없다.
        XCTAssertNil(TimeAdvisor.slot(in: .morning, duration: 1, busy: [(0, 12)]))
    }

    func testOverlappingBlockIsMovedNotTheEarlierOne() {
        let items = [
            TimeAdvisor.Item(id: "a", title: "먼저", day: .tue, startHour: 10, band: .morning, duration: 2),
            TimeAdvisor.Item(id: "b", title: "나중", day: .tue, startHour: 11, band: .morning, duration: 1),
        ]
        let out = TimeAdvisor.proposals(items: items, fixedBusy: [.tue: sleep], openDays: [.tue], history: [])
        XCTAssertEqual(out.map(\.id), ["b"])
        XCTAssertEqual(out.first?.reason, .overlap(with: "먼저"))
        let to = out.first.map { ($0.toStart, $0.toStart + $0.duration) }
        XCTAssertNotNil(to)
        if let to { XCTAssertFalse(to.0 < 12 && 10 < to.1, "옮긴 자리가 또 겹친다") }
    }

    func testLockedBlocksAreNeverProposed() {
        let items = [
            TimeAdvisor.Item(id: "a", title: "회의", day: .tue, startHour: 10, band: .morning, duration: 2, locked: true),
            TimeAdvisor.Item(id: "b", title: "회의", day: .tue, startHour: 10, band: .morning, duration: 2, locked: true),
        ]
        XCTAssertTrue(TimeAdvisor.proposals(items: items, fixedBusy: [.tue: sleep], openDays: [.tue], history: []).isEmpty)
    }

    func testFullDaySpillsToTheLightestDay() {
        // 화요일: 깨어 있는 16시간 중 14시간. 수요일은 비었다.
        let items = (0..<7).map {
            TimeAdvisor.Item(id: "t\($0)", title: "그것 \($0)", day: .tue, startHour: -1, band: .afternoon, duration: 2)
        }
        let out = TimeAdvisor.proposals(items: items, fixedBusy: [.tue: sleep, .wed: sleep],
                                        openDays: [.tue, .wed], history: [])
        XCTAssertFalse(out.isEmpty)
        XCTAssertTrue(out.allSatisfy { $0.fromDay == .tue && $0.toDay == .wed && $0.reason == .overloaded(.tue) })
        // 갈래를 모르는, 시각 없는 일은 옮겨서도 시각을 정하지 않는다.
        XCTAssertTrue(out.allSatisfy { $0.toStart < 0 })
    }

    func testUntimedBlockGetsATimeForItsKind() {
        let items = [TimeAdvisor.Item(id: "a", title: "운동", day: .thu, startHour: -1, band: .morning, duration: 1)]
        let out = TimeAdvisor.proposals(items: items, fixedBusy: [.thu: sleep], openDays: [.thu], history: [])
        XCTAssertEqual(out.first?.toStart, 19)
        XCTAssertEqual(out.first?.reason, .kind(.exercise))
    }

    func testAWellPlacedBlockIsLeftAlone() {
        // 오후의 코딩 — 아침이 더 좋다지만 지금 자리가 나쁜 것은 아니다.
        let items = [TimeAdvisor.Item(id: "a", title: "코딩", day: .thu, startHour: 14, band: .afternoon, duration: 2)]
        XCTAssertTrue(TimeAdvisor.proposals(items: items, fixedBusy: [.thu: sleep], openDays: [.thu], history: []).isEmpty)
    }

    func testCompactionClosesCrumbsBetweenBlocks() {
        // 9–10 · 10:30–11:30 · 12–13 — 사이사이 30분 틈 둘은 쓸 데가 없다.
        // 하나를 옆에 붙이면 버려지던 30분이 뒤의 빈 시간에 붙어 쓸 수 있게 된다.
        let items = [
            TimeAdvisor.Item(id: "a", title: "가", day: .thu, startHour: 9, band: .morning, duration: 1),
            TimeAdvisor.Item(id: "b", title: "나", day: .thu, startHour: 10.5, band: .morning, duration: 1),
            TimeAdvisor.Item(id: "c", title: "다", day: .thu, startHour: 12, band: .afternoon, duration: 1),
        ]
        let out = TimeAdvisor.proposals(items: items, fixedBusy: [.thu: sleep], openDays: [.thu], history: [])
        XCTAssertFalse(out.isEmpty)
        XCTAssertTrue(out.allSatisfy { if case .compact = $0.reason { true } else { false } })
        // 제안을 다 받아들이면 06–23시 안에 한 시간이 안 되는 틈이 남지 않는다.
        var placed = Dictionary(uniqueKeysWithValues: items.map { ($0.id, $0.startHour) })
        for p in out { placed[p.id] = p.toStart }
        let busy = sleep + placed.values.map { ($0, $0 + 1) }
        let crumbs = TimeAdvisor.gaps(busy: busy)
            .map { (max($0.0, 6), min($0.1, 23)) }
            .filter { $0.1 - $0.0 > 1e-6 && $0.1 - $0.0 < TimeAdvisor.crumb }
        XCTAssertTrue(crumbs.isEmpty, "남은 틈: \(crumbs)")
    }

    func testCompactionLeavesAnUnfragmentedDayAlone() {
        // 블록 사이에 틈이 없으면 옮겨도 쓸 수 있는 시간은 같다 — 제안하지 않는다.
        let items = [
            TimeAdvisor.Item(id: "a", title: "가", day: .thu, startHour: 9, band: .morning, duration: 1),
            TimeAdvisor.Item(id: "b", title: "나", day: .thu, startHour: 10, band: .morning, duration: 1),
            TimeAdvisor.Item(id: "c", title: "다", day: .thu, startHour: 15, band: .afternoon, duration: 2),
        ]
        XCTAssertTrue(TimeAdvisor.proposals(items: items, fixedBusy: [.thu: sleep], openDays: [.thu], history: []).isEmpty)
    }

    func testProposalsNeverLandInThePast() {
        let items = [TimeAdvisor.Item(id: "a", title: "코딩", day: .thu, startHour: -1, band: .morning, duration: 1)]
        let out = TimeAdvisor.proposals(items: items, fixedBusy: [.thu: sleep], openDays: [.thu],
                                        today: (.thu, 10.1), history: [])
        XCTAssertEqual(out.first?.toStart, 10.25)
    }
}
