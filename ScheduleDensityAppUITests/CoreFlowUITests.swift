//
//  CoreFlowUITests.swift
//  ScheduleDensityAppUITests
//
//  앱을 실제로 띄워 핵심 흐름을 한 바퀴 돈다 — 할 일을 적고, 무지개를 보고, 설정을 연다.
//  그리고 각 화면에서 접근성 자동 점검(performAccessibilityAudit)을 돌린다.
//

import XCTest

final class CoreFlowUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        // 한국어 화면으로 고정하고, 처음 한 번 뜨는 안내들은 이미 본 것으로 둔다
        // (UserDefaults 인자 도메인 — 앱 코드에 시험용 갈래를 두지 않는다).
        app.launchArguments += [
            // ⚠️ 빼지 말 것. 이 표시가 없으면 시험이 적은 줄이 진짜 스토어 → iCloud → 사람의 기기로 간다
            //    (→ LaunchEnvironment, WeekBlocksStore.swift).
            "-uiTesting",
            "-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR",
            "-hasSeenRainbowOnboarding", "YES",
            "-hasSeenBoltOnboarding", "YES",
            "-hasSeenSplitOnboarding", "YES",
            "-lastSeenWhatsNewVersion", "1.1.14",
            // 같은 기기에서 먼저 돈 첫 실행 시험(FirstRunUITests)이 남긴 단계를 덮는다 —
            // 저장된 단계가 튜토리얼 · 집중이면 탭 막대가 없어 이 시험이 길을 못 찾는다.
            "-firstRunStage", "full",
            "-LeeoSaleOff", "YES",
        ]
        app.launch()
        // 마지막에 타임라인을 보고 있었으면 그대로 열린다. 시험은 늘 목록에서 시작한다.
        let listMode = app.buttons["할 일"].firstMatch
        if listMode.waitForExistence(timeout: 15), !listMode.isSelected { listMode.tap() }
    }

    func testAddTodoThenVisitRainbowAndSettings() throws {
        // 1. 할 일 탭에서 한 줄 적는다.
        let add = barButton("할 일 추가")
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        add.tap()

        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        let title = "UI 시험 \(Int(Date().timeIntervalSince1970) % 100_000)"
        field.typeText(title + "\n")
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5), "적은 할 일이 목록에 선다")
        // 빈 줄에서 한 번 더 엔터 = 다 적었다.
        app.typeText("\n")

        // 2. 걸리는 시간을 칩으로 고르면 언제 할지 제안과 블록 그림이 뜬다.
        let twoHours = app.buttons["2시간"]
        XCTAssertTrue(twoHours.waitForExistence(timeout: 5), "적은 뒤 볼륨 칩이 선다")
        twoHours.tap()
        let accept = app.buttons["이렇게 할게요"]
        XCTAssertTrue(accept.waitForExistence(timeout: 5), "1시간이 넘으면 제안이 뜬다")
        attachScreenshot("볼륨 제안")
        accept.tap()
        XCTAssertTrue(accept.waitForNonExistence(timeout: 5))

        // 3. 무지개는 탭이 아니라 할 일 화면의 단추로 연다.
        barButton("무지개").tap()
        let settings = settingsButton
        XCTAssertTrue(settings.waitForExistence(timeout: 10))

        attachScreenshot("무지개 시트")
        // 4. 설정을 열고 '새로 생긴 것'을 다시 본다.
        settings.tap()
        // 일정 시작 알림은 요금제와 상관없이 첫 화면에 있다.
        let reminder = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "일정 시작 알림")).firstMatch
        for _ in 0..<4 where !reminder.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(reminder.isHittable, "설정에 일정 시작 알림이 없다")
        attachScreenshot("설정 - 일정 시작 알림")
        let whatsNew = app.buttons["새로 생긴 것"]
        var swipes = 0
        while !whatsNew.isHittable && swipes < 12 {
            app.swipeUp()
            swipes += 1
        }
        XCTAssertTrue(whatsNew.isHittable)
        whatsNew.tap()
        let close = app.buttons["whatsNew.close"]
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        close.tap()

        // 5. 시험이 적은 줄은 시험이 지운다. 스토어는 `-uiTesting` 으로 메모리에만 있지만,
        //    그 표시가 빠지는 날에도 'UI 시험 N' 이 사람의 목록에 남지 않게 (2026-11-27 에 실제로 남았다).
        let done = barButton("완료")
        // 접히는 아이폰은 아래로 내리면 위 막대가 단추째 숨는다. 맨 위로 올리면 다시 선다.
        for _ in 0..<4 where !done.waitForExistence(timeout: 2) { app.swipeDown() }
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        // 무지개 시트를 닫고 할 일로.
        let closeRainbow = app.navigationBars["주간 플래너"].buttons["닫기"]
        XCTAssertTrue(closeRainbow.waitForExistence(timeout: 5))
        closeRainbow.tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND NOT (label CONTAINS %@)",
                                                   title, "끝내기")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.swipeLeft()
        app.buttons["삭제"].firstMatch.tap()
        let confirm = app.alerts.buttons["삭제"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(row.waitForNonExistence(timeout: 5), "시험이 적은 줄을 지웠다")
    }

    /// 설정 맨 위의 요금제 줄을 누르면 회원 카드와 그 칸에서 열린 것들이 나온다 (개발 빌드는 늘 Pro 다).
    func testPlanRowOpensMemberCardAndFeatures() throws {
        let rainbow = barButton("무지개")
        XCTAssertTrue(rainbow.waitForExistence(timeout: 15))
        rainbow.tap()
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 10))
        settingsButton.tap()
        let plan = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "무지개 Pro")).firstMatch
        XCTAssertTrue(plan.waitForExistence(timeout: 5), "설정에 요금제 줄이 없다")
        plan.tap()
        let card = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "골드, Pro")).firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 5), "회원 카드가 없다")
        for name in ["홈·잠금 화면 위젯", "회수 장부 전체 기간"] {
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch.exists,
                          "열린 기능에 '\(name)'이 없다")
        }
        attachScreenshot("내 요금제")
        // 카드 아래에서 요금제 화면으로 간다.
        let plans = app.buttons["요금제 보기"]
        for _ in 0..<4 where !plans.isHittable { app.swipeUp(velocity: .slow) }
        attachScreenshot("내 요금제 - 아래")
        plans.tap()
        XCTAssertTrue(app.navigationBars["요금제"].waitForExistence(timeout: 5), "요금제 화면이 열리지 않는다")
        attachScreenshot("요금제 화면")
    }

    /// 상세의 별표 하나로 목록이 갈린다 — '중요한 일' 칸이 서고, 날을 정하라고 권한다. 떼면 예전 목록이다.
    func testStarRaisesTodoAndUnstarRestores() throws {
        let add = barButton("할 일 추가")
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        add.tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        let title = "별표 시험 \(Int(Date().timeIntervalSince1970) % 100_000)"
        field.typeText(title + "\n")
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5))
        app.typeText("\n")
        let quick = app.buttons["금방"]
        XCTAssertTrue(quick.waitForExistence(timeout: 5))
        quick.tap()
        XCTAssertTrue(quick.waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["중요한 일"].exists, "별표가 없으면 칸이 없다")

        app.staticTexts[title].tap()
        let star = barButton("중요로 표시")
        XCTAssertTrue(star.waitForExistence(timeout: 5))
        star.tap()
        let unstar = barButton("중요 표시 거두기")
        XCTAssertTrue(unstar.waitForExistence(timeout: 5))
        attachScreenshot("별표 - 상세")
        app.navigationBars.buttons.element(boundBy: 0).tap()

        let header = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "중요한 일")).firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 5), "별표를 붙이면 '중요한 일' 칸이 선다")
        XCTAssertTrue(app.buttons["날 정하기"].exists, "날이 없는 중요한 일에는 날 정하기를 권한다")
        attachScreenshot("별표 - 목록")

        app.staticTexts[title].tap()
        XCTAssertTrue(unstar.waitForExistence(timeout: 5))
        unstar.tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5))
        XCTAssertFalse(header.exists, "별표를 떼면 칸도 없다")
    }

    /// 사용자 의견: "밀어서 지우면 앱이 죽는다". 단계와 할 일을 밀어서 지워도 앱이 살아 있어야 한다.
    func testSwipeDeleteStepAndTodoDoesNotCrash() throws {
        let add = barButton("할 일 추가")
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        add.tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        let title = "지우기 시험 \(Int(Date().timeIntervalSince1970) % 100_000)"
        field.typeText(title + "\n")
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5))
        app.typeText("\n")
        // 금방 끝나는 일이다 — 제안 없이 칩 줄이 걷힌다.
        let quick = app.buttons["금방"]
        XCTAssertTrue(quick.waitForExistence(timeout: 5))
        quick.tap()
        XCTAssertTrue(quick.waitForNonExistence(timeout: 5))
        XCTAssertFalse(app.buttons["이렇게 할게요"].exists, "금방 끝나는 일에는 제안이 없다")

        // 상세로 들어가 단계 셋을 적는다.
        app.staticTexts[title].tap()
        let stepField = app.textFields["세부 단계"]
        XCTAssertTrue(stepField.waitForExistence(timeout: 5))
        stepField.tap()
        stepField.typeText("첫째\n")
        app.typeText("둘째\n")
        app.typeText("셋째\n")
        app.typeText("\n")

        // 가운데 단계를 고친다 — 줄을 누르면 고치는 시트가 열린다.
        let middle = app.staticTexts["둘째"]
        XCTAssertTrue(middle.waitForExistence(timeout: 5))
        middle.tap()
        let nameField = app.textFields["단계 이름"]
        XCTAssertTrue(nameField.waitForExistence(timeout: 5), "가운데 단계를 눌러 고칠 수 있다")
        nameField.tap()
        app.typeText("고침")
        barButton("완료").tap()
        // 커서가 이름의 어디에 서는지는 기기마다 달라, 고친 글자가 들어갔는지만 본다.
        let edited = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "둘째", "고침")).firstMatch
        XCTAssertTrue(edited.waitForExistence(timeout: 5), "고친 이름이 목록에 선다")

        // 가운데 단계를 밀어서 지운다.
        edited.swipeLeft()
        app.buttons["삭제"].firstMatch.tap()
        let confirm = app.alerts.buttons["삭제"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        XCTAssertTrue(edited.waitForNonExistence(timeout: 5))
        XCTAssertEqual(app.state, .runningForeground)

        // 목록으로 돌아가 할 일 자체를 밀어서 지운다.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 5))
        row.swipeLeft()
        app.buttons["삭제"].firstMatch.tap()
        let confirm2 = app.alerts.buttons["삭제"]
        XCTAssertTrue(confirm2.waitForExistence(timeout: 5))
        confirm2.tap()
        XCTAssertTrue(row.waitForNonExistence(timeout: 5))
        sleep(1)
        XCTAssertEqual(app.state, .runningForeground)
    }

    func testAccessibilityAuditOnMainScreens() throws {
        // 점검이 찾은 문제를 한 번에 다 보이게 한다(첫 문제에서 멈추면 하나씩 고치며 몇 번을 돌려야 한다).
        continueAfterFailure = true
        XCTAssertTrue(barButton("할 일 추가").waitForExistence(timeout: 15))
        try app.performAccessibilityAudit(for: auditTypes, issueHandler)

        barButton("무지개").tap()
        XCTAssertTrue(settingsButton.waitForExistence(timeout: 10))
        // 무지개는 칸이 천 개가 넘어, 모든 점검을 한 번에 돌리면 "시간 안에 못 끝냄"으로 떨어진다
        // (일정이 있을 때). 같은 점검을 종류별로 나눠 돌린다 — 보는 것은 그대로다.
        let kinds: [XCUIAccessibilityAuditType] = [.contrast, .elementDetection, .hitRegion,
                                                   .sufficientElementDescription, .dynamicType,
                                                   .textClipped, .trait]
        for kind in kinds {
            try app.performAccessibilityAudit(for: kind, issueHandler)
        }
    }

    /// 목록 ↔ 타임라인. 타임라인에서는 할 일이 아래 알약 한 줄로 줄고, 끌어 놓으면 그 시각에 선다.
    func testTimelineModeShrinksTodosAndPlacesOnDrop() throws {
        let add = barButton("할 일 추가")
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        add.tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        let title = "기획서 초안 \(Int(Date().timeIntervalSince1970) % 1000)"
        field.typeText(title + "\n")
        app.typeText("논문 읽기\n")
        app.typeText("\n")
        attachScreenshot("목록 모드")

        let timeline = app.buttons["타임라인"]
        XCTAssertTrue(timeline.waitForExistence(timeout: 5))
        timeline.tap()
        sleep(2)
        attachScreenshot("타임라인 모드")

        let chip = app.staticTexts[title].firstMatch
        XCTAssertTrue(chip.waitForExistence(timeout: 5), "할 일이 알약으로 아래에 선다")
        XCTAssertGreaterThan(chip.frame.minY, app.frame.midY, "타임라인 아래에 선다")
        let target = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.55))
        // 바쁜 Mac 의 시뮬레이터는 끌기가 늦게 따라온다. 넉넉히 누르고, 놓기 전에 머문다.
        chip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 2.0, thenDragTo: target, withVelocity: .slow, thenHoldForDuration: 2.0)
        sleep(2)
        attachScreenshot("끌어 놓은 뒤")

        // 놓은 직후에는 '되돌리기' 한 번으로 아래 줄에 돌아온다.
        let placed = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@", title + ", ")).firstMatch
        XCTAssertTrue(placed.waitForExistence(timeout: 5), "타임라인에 선다")
        app.buttons["되돌리기"].tap()
        XCTAssertTrue(chip.waitForExistence(timeout: 5), "되돌리면 할 일 줄에 돌아온다")
        XCTAssertTrue(placed.waitForNonExistence(timeout: 5), "타임라인에서는 내려간다")

        // 나중에는 블록을 눌러 되돌린다.
        sleep(1)
        chip.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 2.0, thenDragTo: target, withVelocity: .slow, thenHoldForDuration: 2.0)
        XCTAssertTrue(placed.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["되돌리기"].waitForNonExistence(timeout: 15), "되돌리기는 잠깐만 선다")

        // 블록 위를 그냥 쓸면 화면이 넘어간다 — 옮기기 손짓이 스크롤을 막거나 블록을 끌고 가면 안 된다.
        let resting = placed.label
        let top = placed.frame.minY
        let finger = placed.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        finger.press(forDuration: 0.05, thenDragTo: finger.withOffset(CGVector(dx: 0, dy: -120)))
        sleep(1)
        let scrolled = placed.frame.minY
        XCTAssertLessThan(scrolled, top - 40, "블록 위를 쓸어도 스크롤된다")
        XCTAssertEqual(placed.label, resting, "쓸었다고 블록이 옮겨지면 안 된다")
        let back0 = app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: placed.frame.midX, dy: placed.frame.midY))
        back0.press(forDuration: 0.05, thenDragTo: back0.withOffset(CGVector(dx: 0, dy: 120)))
        sleep(1)

        // 놓인 블록은 길게 눌러 다른 시각으로 옮긴다. 되돌리기는 옮기기 전 자리로 돌려놓는다.
        let before = placed.label
        let grip = placed.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        grip.press(forDuration: 0.8, thenDragTo: grip.withOffset(CGVector(dx: 0, dy: -150)),
                   withVelocity: .slow, thenHoldForDuration: 0.4)
        sleep(1)
        attachScreenshot("옮긴 뒤")
        XCTAssertNotEqual(placed.label, before, "옮기면 시각이 바뀐다")
        XCTAssertFalse(app.buttons["할 일로 되돌리기"].exists, "옮긴 손이 누르기로 읽혀 카드가 뜨면 안 된다")
        app.buttons["되돌리기"].tap()
        sleep(1)
        XCTAssertEqual(placed.label, before, "되돌리면 옮기기 전 시각이다")

        placed.tap()
        let back = app.buttons["할 일로 되돌리기"]
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["시간 바꾸기"].exists, "카드에서도 시각을 고칠 수 있다")
        sleep(1)
        attachScreenshot("블록 카드")
        back.tap()
        XCTAssertTrue(chip.waitForExistence(timeout: 5), "카드에서도 할 일 줄로 돌아온다")
        XCTAssertTrue(placed.waitForNonExistence(timeout: 5))

        app.buttons["할 일"].firstMatch.tap()
        sleep(1)
        attachScreenshot("다시 목록")
    }

    private func attachScreenshot(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// 화면 막대의 단추. 접히는 아이폰은 같은 단추를 위 막대가 아니라 옆의 세로 도구 막대에 세운다
    /// (iOS 27.1 iPhone Duo) — 어느 막대에 서든 같은 이름으로 찾는다.
    private func barButton(_ label: String) -> XCUIElement {
        let bars = [XCUIElement.ElementType.navigationBar, .toolbar].map { NSNumber(value: $0.rawValue) }
        return app.descendants(matching: .any)
            .matching(NSPredicate(format: "elementType IN %@", bars))
            .buttons[label].firstMatch
    }

    /// 설정 단추. 맥 소개를 아직 안 봤으면 라벨이 "설정, 새로 볼 것 있음"이 된다.
    /// 할 일 화면에도 설정 단추가 있어, 무지개 막대('주간 플래너')와 접히는 아이폰의 세로 도구 막대에서만 찾는다.
    private var settingsButton: XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "(elementType == %d AND identifier == %@) OR elementType == %d",
                                  XCUIElement.ElementType.navigationBar.rawValue, "주간 플래너",
                                  XCUIElement.ElementType.toolbar.rawValue))
            .buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "설정")).firstMatch
    }

    /// 모든 점검을 돌린다. 거르는 것은 아래 `issueHandler` 에 근거와 함께 적은 시스템 몫뿐이다.
    private var auditTypes: XCUIAccessibilityAuditType {
        .all
    }

    /// 걸러 내는 것은 **시스템이 그린 것**뿐이다. 앱이 그린 요소의 문제는 그대로 실패로 둔다.
    private func issueHandler(_ issue: XCUIAccessibilityAuditIssue) -> Bool {
        // 탭 막대·내비게이션 막대는 UIKit 이 그린다. 큰 글씨에서 잘리는 것은 앱이 고칠 수 없다.
        if issue.auditType == .dynamicType,
           let element = issue.element,
           element.elementType == .tab || element.elementType == .tabBar || element.elementType == .navigationBar {
            return true
        }
        // 내비게이션 막대의 유리(Liquid Glass) 단추는 시스템이 뒤 내용에 따라 글자색을 바꿔 그리고,
        // 막대 안 글자 크기도 시스템이 정한다(큰 글씨는 길게 눌러 보는 큰 내용 뷰어로 대신한다).
        // 점검은 그 둘을 앱 문제로 잡아 오탐이 난다. 막대 **뒤로 스크롤돼 흐리게 비치는** 목록 줄도 같다.
        // 막대 높이 안(위)에 있는 것만 걸러 낸다.
        if issue.auditType == .contrast || issue.auditType == .dynamicType,
           let element = issue.element,
           // 무지개는 시트라 막대가 둘이다(뒤의 할 일 · 앞의 무지개). 더 아래에 있는 막대를 기준으로.
           let barBottom = app.navigationBars.allElementsBoundByIndex.map(\.frame.maxY).max(),
           element.frame.midY < barBottom {
            return true
        }
        // 무지개 날짜 칸은 40pt 격자라 글자 크기에 상한(accessibility1)을 일부러 두었다
        // (TimelineDensityView.DateRow). '일부만 지원'은 그 상한을 말하는 것이다.
        if issue.auditType == .dynamicType, issue.compactDescription.contains("partially") {
            return true
        }
        return false
    }
}
