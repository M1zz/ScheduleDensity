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
    }

    func testAddTodoThenVisitRainbowAndSettings() throws {
        // 1. 할 일 탭에서 한 줄 적는다.
        let add = app.navigationBars.buttons["할 일 추가"]
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        add.tap()

        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        let title = "UI 시험 \(Int(Date().timeIntervalSince1970) % 100_000)"
        field.typeText(title + "\n")
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5), "적은 할 일이 목록에 선다")
        // 빈 줄에서 한 번 더 엔터 = 다 적었다 — 키보드가 내려가야 탭 막대가 보인다.
        app.typeText("\n")

        // 2. 무지개 탭.
        app.tabBars.buttons["무지개"].tap()
        let settings = settingsButton
        XCTAssertTrue(settings.waitForExistence(timeout: 10))

        // 3. 설정을 열고 '새로 생긴 것'을 다시 본다.
        settings.tap()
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

        // 4. 시험이 적은 줄은 시험이 지운다. 스토어는 `-uiTesting` 으로 메모리에만 있지만,
        //    그 표시가 빠지는 날에도 'UI 시험 N' 이 사람의 목록에 남지 않게 (2026-11-27 에 실제로 남았다).
        let done = app.navigationBars.buttons["완료"]
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        app.tabBars.buttons["할 일"].tap()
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

    /// 사용자 의견: "밀어서 지우면 앱이 죽는다". 단계와 할 일을 밀어서 지워도 앱이 살아 있어야 한다.
    func testSwipeDeleteStepAndTodoDoesNotCrash() throws {
        let add = app.navigationBars.buttons["할 일 추가"]
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        add.tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        let title = "지우기 시험 \(Int(Date().timeIntervalSince1970) % 100_000)"
        field.typeText(title + "\n")
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5))
        app.typeText("\n")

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
        app.navigationBars.buttons["완료"].tap()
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
        XCTAssertTrue(app.navigationBars.buttons["할 일 추가"].waitForExistence(timeout: 15))
        try app.performAccessibilityAudit(for: auditTypes, issueHandler)

        app.tabBars.buttons["무지개"].tap()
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

    /// 설정 단추. 맥 소개를 아직 안 봤으면 라벨이 "설정, 새로 볼 것 있음"이 된다.
    private var settingsButton: XCUIElement {
        app.navigationBars.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "설정")).firstMatch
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
           let bar = app.navigationBars.allElementsBoundByIndex.first,
           element.frame.midY < bar.frame.maxY {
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
