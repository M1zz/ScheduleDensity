# QA 보고서 — 욕망의 무지개

- 날짜: 2026-12-15
- 검사한 커밋: 0e17e6d
- 기기: iPhone 16 Plus 실기기 (UDID 00008140-001143310113001C) — 빌드만 했고 앱은 켜지 않았다
- **판정: 사람이 봐야 함 — 시험을 돌리지 못했다 (막힘)**

## ⛔ 막힘

QA 시험 폴더 `ScheduleDensityAppUITests/QA/` 가 빌드에 들어가지 않는다.

- 이 프로젝트는 XcodeGen(`ScheduleDensityApp.project.yml`)으로 만든 것이고, `project.pbxproj` 에는
  시험 파일이 하나씩 적혀 있다(`CoreFlowUITests.swift`, `FirstRunUITests.swift`). 새 파일이 저절로 들어가는 폴더 방식이 아니다.
- 확인: `QA/QAStoreClaimsUITests.swift` 를 둔 채 `xcodebuild build-for-testing` (실기기 대상)을 돌렸다.
  빌드는 통과했지만 만들어진 `ScheduleDensityAppUITests.xctest` 안에 `QAStoreClaimsUITests` 기호가 0개였다
  (기존 `CoreFlowUITests` 는 6개). 즉 QA 시험은 컴파일되지 않는다.
- 지시대로 프로젝트 파일은 고치지 않고 여기서 멈췄다.

**풀려면 (사람이 할 일):** 레포에서 `xcodegen generate` 를 한 번 돌려 `QA/` 를 시험 타겟에 넣고 커밋한다.
그다음 QA 를 다시 돌리면 이미 써 둔 시험이 바로 잡힌다.

## 버그

없음 — 앱을 실행하지 못해 버그를 찾을 기회가 없었다. "버그가 없다" 는 뜻이 아니다.

## 확인한 것

- 앱과 시험 타겟이 실기기용으로 빌드된다 (0e17e6d, 경고 없이 끝남). 이것 말고는 확인한 것이 없다.

## 사람이 볼 것

- **데이터 저장 시험 방법:** 기존 시험의 `-uiTesting` 표시는 저장소를 메모리에만 둔다고 적혀 있다.
  그러면 "강제로 끄고 다시 켜도 남는가" 를 그 표시 아래에서 확인할 수 없다. 표시를 빼면 시험이 적은 줄이
  iCloud 로 퍼져 다른 기기(맥 · 다른 폰)에 닿는다 — 이번 실행 조건(다른 기기는 건드리지 않음)에 어긋난다.
  디스크에는 남되 iCloud 로는 안 가는 시험용 저장 방식이 있는지 개발 쪽이 정해 줘야 저장 시험이 뜻을 갖는다.
- 시뮬레이터 · 자동으로 원래 못 보는 것: 홈 · 잠금 화면 위젯, 다이나믹 아일랜드 · 잠금 화면 타이머,
  캘린더에서 가져오기(권한 창), 초대 링크 공유(다른 사람 계정), 무지개 Pro 결제, 맥과 iCloud 동기화, Siri.

## 못 한 것

막힘 때문에 아래 전부를 하지 못했다.

1. 핵심 기능 끝까지 — 할 일 적기, 단계 쪼개기 · 두 물음, 번개로 맨 위에, 단계 순서, 무지개 격자, 타이머
2. 데이터 저장 (끄고 다시 켜기, 설정 남기)
3. 다국어 ko · en-US 화면 돌기 (번역 빠짐 · 잘림 · 죽음)
4. 주요 화면 버튼 눌러 보기
5. 나머지 언어 23개(en-GB, zh-Hant, zh-Hans, ja, de, es, fr, it, pt-BR, ru, cs, da, el, fi, id, nb, nl, pl, sv, th, tr, vi, ar) — 이번 범위 밖

써 둔 시험(빌드에 들어가면 돌아감): `ScheduleDensityAppUITests/QA/QAStoreClaimsUITests.swift`
— 단계 쪼개기, 번개 정렬, 무지개 열고 닫기, 다시 켠 뒤 남기, ko · en-US 화면의 키 노출 · 한글 섞임.
한 번도 돌려 보지 않았으므로 처음 돌릴 때 요소 찾기가 틀린 곳이 있을 수 있다.
