//
//  QAStoreClaimsUITests.swift
//  ScheduleDensityAppUITests/QA
//
//  QA 세션이 쓴 시험 — 스토어 설명(APPSTORE.md)이 약속한 일을 바깥에서 눌러 본다.
//  화면 찾는 법은 CoreFlowUITests 에서 배웠다. 앱 소스는 보지 않았다.
//
//  ⚠️ 이 폴더는 XcodeGen 프로젝트에 아직 들어 있지 않다. `xcodegen generate` 를 한 번 돌려야 빌드에 잡힌다.
//

import XCTest

final class QAStoreClaimsUITests: XCTestCase {

    private func makeApp(lang: String = "ko", locale: String = "ko_KR") -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += [
            "-uiTesting",
            "-AppleLanguages", "(\(lang))", "-AppleLocale", locale,
            "-hasSeenRainbowOnboarding", "YES",
            "-hasSeenBoltOnboarding", "YES",
            "-hasSeenSplitOnboarding", "YES",
            "-lastSeenWhatsNewVersion", "9999",
            "-firstRunStage", "full",
            "-LeeoSaleOff", "YES",
        ]
        return app
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: 1. 핵심 기능

    /// "큰 일을 단계로 쪼갠다" — 할 일을 적고 단계 둘을 적으면 상세에 둘 다 선다.
    func testSplitTodoIntoSteps() throws {
        let app = makeApp()
        app.launch()
        let title = addTodo(app, prefix: "QA 쪼개기")
        app.staticTexts[title].tap()
        let stepField = app.textFields["세부 단계"]
        XCTAssertTrue(stepField.waitForExistence(timeout: 5))
        stepField.tap()
        stepField.typeText("자료 찾기\n")
        app.typeText("초안 쓰기\n")
        app.typeText("\n")
        XCTAssertTrue(app.staticTexts["자료 찾기"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["초안 쓰기"].exists)
        shot(app, "split")
    }

    /// "할 일을 오른쪽으로 밀어 번개를 붙이면 맨 위에 선다".
    func testBoltMovesTodoToTop() throws {
        let app = makeApp()
        app.launch()
        let first = addTodo(app, prefix: "QA 번개A")
        let second = addTodo(app, prefix: "QA 번개B")
        let rowA = row(app, first)
        rowA.swipeRight()
        let bolt = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "번개")).firstMatch
        XCTAssertTrue(bolt.waitForExistence(timeout: 5), "오른쪽으로 밀면 번개 단추가 있다")
        bolt.tap()
        sleep(1)
        XCTAssertLessThan(row(app, first).frame.minY, row(app, second).frame.minY, "번개 붙은 일이 위에 선다")
    }

    /// "무지개는 한 주를 격자로 그린다" — 무지개 화면이 열리고 닫힌다.
    func testRainbowOpensAndCloses() throws {
        let app = makeApp()
        app.launch()
        let rainbow = app.navigationBars.buttons["무지개"]
        XCTAssertTrue(rainbow.waitForExistence(timeout: 15))
        rainbow.tap()
        let bar = app.navigationBars["주간 플래너"]
        XCTAssertTrue(bar.waitForExistence(timeout: 10))
        bar.buttons["닫기"].tap()
        XCTAssertTrue(app.navigationBars.buttons["할 일 추가"].waitForExistence(timeout: 5))
    }

    // MARK: 2. 데이터 저장

    /// 적은 할 일이 강제로 끄고 다시 켠 뒤에도 남는다.
    /// ⚠️ `-uiTesting` 은 메모리 저장소라 이 시험은 그 표시 아래에선 뜻이 없다 — 보고서 참고.
    func testTodoSurvivesRelaunch() throws {
        let app = makeApp()
        app.launch()
        let title = addTodo(app, prefix: "QA 저장")
        app.terminate()
        app.launch()
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 15), "다시 켠 목록에 적은 일이 있다")
        deleteTodo(app, title)
    }

    // MARK: 3. 다국어

    func testKoreanMainScreens() throws { try walkMainScreens(lang: "ko", locale: "ko_KR") }
    func testEnglishMainScreens() throws { try walkMainScreens(lang: "en-US", locale: "en_US") }

    private func walkMainScreens(lang: String, locale: String) throws {
        let app = makeApp(lang: lang, locale: locale)
        app.launch()
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 15))
        checkTexts(app, lang: lang, screen: "todo")
        // 무지개 단추는 막대의 가운데쯤 — 언어마다 이름이 달라 자리로 찾는다.
        let barButtons = app.navigationBars.firstMatch.buttons.allElementsBoundByIndex
        for (i, b) in barButtons.enumerated() where b.isHittable {
            b.tap(); sleep(2)
            XCTAssertEqual(app.state, .runningForeground, "\(lang) 막대 단추 \(i) 에서 죽지 않는다")
            checkTexts(app, lang: lang, screen: "bar\(i)")
            // 돌아갈 길
            if app.navigationBars.count > 1 || app.sheets.count > 0 {
                app.swipeDown(velocity: .fast)
                sleep(1)
            }
        }
    }

    private func checkTexts(_ app: XCUIApplication, lang: String, screen: String) {
        shot(app, "\(lang)-\(screen)")
        let labels = app.staticTexts.allElementsBoundByIndex.map(\.label)
            + app.buttons.allElementsBoundByIndex.map(\.label)
        for label in labels {
            XCTAssertNil(label.range(of: #"^[a-z]+(\.[a-zA-Z_]+)+$"#, options: .regularExpression),
                         "\(lang)/\(screen): 키가 그대로 보인다 — \(label)")
            if lang.hasPrefix("en") {
                XCTAssertNil(label.range(of: #"[가-힣]"#, options: .regularExpression),
                             "\(lang)/\(screen): 영어 화면에 한글 — \(label)")
            }
        }
    }

    // MARK: 도우미

    @discardableResult
    private func addTodo(_ app: XCUIApplication, prefix: String) -> String {
        let add = app.navigationBars.buttons["할 일 추가"]
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        add.tap()
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        let title = "\(prefix) \(Int(Date().timeIntervalSince1970) % 100_000)"
        field.typeText(title + "\n")
        XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 5))
        app.typeText("\n")
        let quick = app.buttons["금방"]
        if quick.waitForExistence(timeout: 3) { quick.tap() }
        return title
    }

    private func row(_ app: XCUIApplication, _ title: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ AND NOT (label CONTAINS %@)", title, "끝내기")).firstMatch
    }

    private func deleteTodo(_ app: XCUIApplication, _ title: String) {
        let r = row(app, title)
        guard r.waitForExistence(timeout: 5) else { return }
        r.swipeLeft()
        app.buttons["삭제"].firstMatch.tap()
        let confirm = app.alerts.buttons["삭제"]
        if confirm.waitForExistence(timeout: 5) { confirm.tap() }
    }

    private func shot(_ app: XCUIApplication, _ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }
}
