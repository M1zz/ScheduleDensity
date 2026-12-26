//
//  WeekBlocksUITests.swift
//  WeekBlocksUITests
//
//  앱을 실제로 띄워 한 바퀴 돈다 — 켜기 → (첫 안내/새 소식 닫기) → 주 넘기기 → 회고 열고 닫기 →
//  설정 창(⌘,) 열고 닫기. 그리고 손쉬운 사용 자동 점검.
//
//  ⚠️ `-uiTesting` 으로 띄운다. 그러면 앱은 **메모리 안 스토어로만** 돌고, 사람의 iCloud·캘린더·
//     위젯·공유 상자에 쓰지 않는다 (→ LaunchEnvironment.swift). 통계도 끈다(`-usage.optOut YES`).
//  ⚠️ 화면 말은 한국어로 고정한다 — 단추를 이름으로 찾는다.
//

import XCTest

final class WeekBlocksUITests: XCTestCase {

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        // `-uiTesting` 은 값이 없어서 맨 끝에 둔다 — 앞에 두면 다음 인자를 제 값으로 삼켜 "YES" 가
        // 홀로 남고, macOS 가 그것을 열 파일로 받아들여 창 없이 켜진다.
        app.launchArguments += ["-usage.optOut", "YES",
                                "-AppleLanguages", "(ko)", "-AppleLocale", "ko_KR", "-uiTesting"]
        app.launch()
        dismissLaunchSheets()
    }

    override func tearDownWithError() throws {
        app.terminate()
    }

    /// 켜자마자 뜰 수 있는 시트 둘 — 처음 온 사람의 안내, 업데이트한 사람의 새 소식.
    private func dismissLaunchSheets() {
        let skip = app.buttons["건너뛰기"]
        let start = app.buttons["시작하기"]
        // 둘 다 몇 초 뒤에 뜬다(창이 자리 잡은 다음). 넉넉히 기다린다.
        let deadline = Date().addingTimeInterval(8)
        while Date() < deadline {
            if skip.exists { skip.click(); break }
            if start.exists { start.click(); break }
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
    }

    func testCoreLoop() throws {
        let window = app.windows.firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 10))

        // 넘기기 · 회고 · 일정 조정 제안은 주간에만 선다. 앱은 지난번에 닫은 화면(오늘 하루일 수 있다)으로
        // 켜지므로 먼저 주간(⌘2)을 연다.
        app.typeKey("2", modifierFlags: .command)

        // 주 넘기기 — 화살표 단추에 단 이름(지난주·다음 주)으로 찾는다.
        let next = app.buttons.matching(NSPredicate(format: "label IN %@", ["다음 주", "다음 날"])).firstMatch
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        next.click()
        app.buttons.matching(NSPredicate(format: "label IN %@", ["지난주", "전날"])).firstMatch.click()

        // 회고 — 도구 막대의 '더 보기' 메뉴에서 열고 닫는다.
        let more = app.toolbars.menuButtons.firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 5))
        more.click()
        let reflection = app.menuItems["회고"]
        XCTAssertTrue(reflection.waitForExistence(timeout: 5))
        reflection.click()
        XCTAssertTrue(app.sheets.firstMatch.waitForExistence(timeout: 5))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(app.sheets.firstMatch.waitForNonExistence(timeout: 5))

        // 일정 조정 제안 — 도구 막대에는 제안이 있을 때만 서므로, 빈 주에는 '더 보기' 메뉴에서 연다.
        // 옮길 것이 없다고 말하고, 닫기로 닫힌다.
        more.click()
        let advice = app.menuItems["일정 조정 제안"]
        XCTAssertTrue(advice.waitForExistence(timeout: 5))
        advice.click()
        XCTAssertTrue(app.staticTexts["지금은 옮길 것이 없습니다"].waitForExistence(timeout: 5))
        // 안내 띠의 X 도 "닫기" 라 시트 안의 것으로 짚는다.
        app.sheets.buttons["닫기"].firstMatch.click()
        // 닫히는 데 한 박자가 걸린다 — "지금 없다" 가 아니라 "곧 사라진다" 를 본다.
        XCTAssertTrue(app.staticTexts["지금은 옮길 것이 없습니다"].waitForNonExistence(timeout: 5))

        // 설정 — 표준 설정 창(⌘,)을 열고, 주간 계획 묶음이 서 있는지 보고, 윈도우 ▸ 닫기(⌘W)로 닫는다.
        app.typeKey(",", modifierFlags: .command)
        let weekly = app.staticTexts["주간 계획"]
        XCTAssertTrue(weekly.waitForExistence(timeout: 5))
        // ⌘W 를 글쇠로 보내지 않는다 — 입력기가 한글이면 시험이 보낸 'w' 가 먹지 않고, 다른 앱이 앞에 나와 있으면
        // 남의 창이 닫힌다. 메뉴의 '닫기' 가 ⌘W 와 같은 일을 한다.
        app.menuBars.menuBarItems["윈도우"].click()
        app.menuItems["performClose:"].click()
        XCTAssertTrue(weekly.waitForNonExistence(timeout: 5))
    }

    func testAccessibilityAudit() throws {
        // 걸린 것을 한 번에 다 보이게 — 첫 문제에서 멈추면 하나씩 고치며 여러 번 돌려야 한다.
        continueAfterFailure = true
        XCTAssertTrue(app.windows.firstMatch.waitForExistence(timeout: 10))
        try app.performAccessibilityAudit { issue in
            // 마우스가 올라가 있으면 뜨는 도움말 풍선은 시스템이 그린다 — 앱의 요소가 아니다.
            // 걸러 내는 것은 사람이 짚지 않는 것뿐이다.
            //  - 도움말 풍선: 마우스가 올라가 있으면 시스템이 그린다.
            //  - 이름 없는 묶음(창 전체 · 나뉜 칸): 안의 요소들이 저마다 이름을 갖고, 묶음 자체는 읽히지 않는다.
            print("AUDIT", issue.auditType.rawValue, issue.compactDescription, issue.element?.label ?? "-", issue.element?.frame ?? .zero, issue.element?.elementType.rawValue ?? 0)
            guard let type = issue.element?.elementType else { return false }
            if type == .helpTag { return true }
            //  - 메뉴 단추: 표준 Menu 는 '누르기' 가 아니라 '메뉴 보기' 동작으로 열린다. 점검은 누르기만 센다.
            if type == .menuButton && issue.auditType == .action { return true }
            return issue.auditType == .sufficientElementDescription && (type == .group || type == .splitGroup)
        }
    }
}
