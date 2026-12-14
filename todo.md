# ScheduleDensity 패밀리 — 할 일 목록

iOS 앱(ScheduleDensity)과 macOS 앱(WeekBlocks)을 하나의 Xcode 프로젝트에서
두 개의 타깃으로 관리하는 "같은 패밀리" 구조.

## 지금 할 것

여기만 보면 된다. 정할 것 · 언젠가 할 것 · 눌러 볼 것은 **파일 맨 아래 '언젠가' 절**에 있다 — 지금은 안 봐도 된다.
거기서 하나를 하기로 정하면 이 절로 올린다. 괄호 안 날짜는 자세한 사정이 적힌 작업 기록 절이다.

### 1. 사람이 지금 할 것
- [ ] 맥 할 일 판의 'UI 시험 11160' · 'UI 시험 77848' 지우기 — 카드 오른쪽 클릭 ▸ 삭제 (12-10)
- [ ] 맥 수정 둘(늦게 내려온 두 벌 정리 · 카드 X 단추)과 아이폰 UI 시험 격리를 커밋하고 다음 배포에 싣기 (12-10)

### 2. App Store Connect (사람)
- [ ] 요금제: docs/IAP_PRODUCTS.md 순서대로 ($2.99 · $14.99 · $39.99, 가족 공유 켬). 아이폰 · 맥 값을 똑같이 (10-17)
- [ ] 아이폰 IAP 심사용 스크린샷 3장 (docs/screenshots/iap/pro-*.png) — 아직 없다 (10-17)
- [ ] 23개 언어 6.9″ · 6.5″ 슬롯에서 6번째 스크린샷 삭제, 미리보기 영상 · 부제 · 프로모션 텍스트에 '무료' · 가격 없는지 (10-17 리젝 2.3.7)
- [ ] 가격 및 사용 가능 여부 ▸ Apple Silicon Mac 에 아이폰 앱 노출 끄기 (11-17)
- [ ] 개인정보 라벨: 사용 데이터(제품 상호작용), 사용자와 연결 안 됨 (09-27)
- [ ] 허브 사용량 0: CloudKit Console ▸ FeedbackHub ▸ Production 에 UsageEvent · UsageSnapshot 과 appId 인덱스(Queryable) (09-30)

### 3. CloudKit Production 스키마 배포 (사람, 맥 · 아이폰 함께)
- [ ] 디버그 빌드의 표본 올리기 → Development 콘솔에서 칸 확인 → Production 배포. 빠지면 그 칸을 처음 쓰는 순간 미러링이 통째로 멈춘다.
      대상: `CD_Project` · `BacklogItem.projectID` · `parentToken` · `labelRaw` · `isManualWeight` · `PlanBlock.iconName` · `Routine.sessionStartsRaw` (09-21 프로젝트 절, 08-22 · 08-23)

---

## 작업 기록 (최근 것이 위)

## ▶ 맥 '오늘' 타임라인: 배경은 옅은 띠, 할 일은 카드 (2026-12-14, 맥 빌드 · 시험 모드 화면 확인 · 커밋 안 함)
- [x] 기본 화면은 일간 타임라인 그대로(지금 시각부터). 따로 만든 목록 화면(TodayAgendaView)은 사용자 뜻에 따라 지웠다
- [x] DayScheduleView.quietsBackground: 루틴(수면 · 회사 · 끼니 · 운동)은 흐린 알약 + 회색 바탕 띠 + 흐린 글자, 계획 블록은 제 색으로 물든 카드. 기본 화면에서만 켠다
- [x] DEBUG: `-uiTesting -seedSample -debugTodayFromHour 7` 로 견본 하루를 찍어 볼 수 있다
- [x] 오늘 하루 + 오늘 할 일을 한눈에: 기본 화면은 창 높이에 맞춘 두 판(ContentView.todayBoard). 하루는 0~24시 전부(지난 일정 포함), 판 안에서만 스크롤하고 열면 지금으로(DayScheduleView.scrollsTimeline · nowAnchorID). 옆 할 일 판은 기본 펼침(showsDaySides.v2), 오늘의 계획(회고) 판은 계획 보기에서만. 폭 1100/720
- [ ] 넓은 창에서 할 일 판 폭(400 지정)이 실제로 지켜지는지 보기
- [x] 옆 할 일 판을 타임라인 결로: 파스텔 카드 격자 → 제 색 옅은 바탕 + 얇은 테두리 줄(TodayTodoRow, listsToday)
- [x] 두 판 동기화: 오늘 시간표 블록이 옆 판 맨 위에 같은 순서·색·시각으로(ScheduledBlockRow), 끝냄 동그라미 공유, 가리키면 양쪽이 함께 밝아짐, 줄을 누르면 타임라인이 그 블록으로 스크롤. 올린 일은 '시간 안 정함'에서 빠짐
- [ ] 진짜 데이터로 낮에 확인 (가리키기 · 누르기 동기화 손으로 확인)
- [ ] 진짜 데이터 낮 시간대에 보기 (회사 9시간 띠가 여전히 길다 — 접을지)
- [ ] 같은 구분을 아이폰 하루 화면에도

## ▶ 맥: 기본 화면은 '오늘' 하나만 (2026-12-14, 맥 빌드 성공 · 화면 확인 안 함 · 커밋 안 함)
철학 (아이폰 · 맥 같음): 하나에 집중 · 실행 가능한 크기로 쪼개기 · 과부하 막기
- [x] 창 제목 '오늘' + 날짜. 오늘 할 카드와 접힌 '언젠가'만. 프로젝트 · 전체 보기 · 개수 · 더 보기는 감춘다 (isSimple)
- [x] 고침: 기본은 **오늘 하루 시간표** 한 장. 오늘의 계획 · 할 일 판은 도구 막대 '할 일'(⌥⌘T)로 옆에 펼친다 (showsDaySides). 접힌 채 ⌘N 이면 펼치고 빈 칸을 연다. 계획을 닫으면 오늘로 돌아온다
- [ ] 처음 온 사람(level < .views)에게도 일간이 바로 서는데 괜찮은지 확인
- [x] 덜어 내기: '오늘'은 지금 시각부터(지난 시간 · 새벽 수면 접음, ContentView.dayWindow), '열 자동' 고르기 뺌, 판을 접으면 폭 720 가운데
- [ ] 다시 띄워 '휑함'이 줄었는지 사용자와 같이 보기
- [x] '계획 보기'(⌘B)를 켠 일간에서도 내일 미리 보기 · 요일 띠를 세우지 않는다 (ContentView.showsDayGlance)
- [x] 무지개 그리는 중 캐시가 바뀌어 죽던 것 → 화면에 안 드러나는 캐시 · 레인 표는 @ObservationIgnored
- [ ] 접근성 점검: 무지개 시트의 '12. 23.' 날짜 글자 대비 1건 — 시트 아래 가장자리에 걸린 것인지 확인
- [ ] 맥 화면을 직접 열어 확인

## ▶ 무지개를 열 때 '로딩 중' 없애기 (2026-12-14, 아이폰 빌드 · 단위/UI 시험 통과 · 접근성 점검 다시 도는 중 · 커밋 안 함)
- [x] 밀도 · 레인 배치를 ScheduleViewModel 에 보관. 일정 지문(내용 · 기간 · 설정 · 오늘)이 같으면 다시 세지 않는다
- [x] 켠 뒤 1초에 미리 세고, 무지개가 닫혀 있는 동안 저장이 있으면(1초 모아) 다시 세어 둔다
- [x] 시트가 설 때 보관한 답부터 그린다 — 지운 일정이 섞였으면 쓰지 않는다
- [x] 처음 세는 동안은 '로딩 중' 대신 숨 쉬는 빈 무지개 (RainbowSkeleton), 다 세면 스며들듯 바뀐다
- [x] 접근성 점검 시험: 무지개가 시트가 되어 막대가 둘 — 아래쪽 막대 기준으로 거른다
- [ ] 실기기에서 무지개를 여러 번 열어 보기
- [ ] 맥 앱 정리 — 사용자가 짚어 줄 포인트를 받아서

## ▶ 무지개 위 '걸려 있는 일' — 일마다 한 줄 막대 (2026-12-14, 아이폰 빌드 · UI 시험 통과 · 시뮬레이터 화면 확인 · 커밋 안 함)
- [x] 이름 · "12월 18일까지 · 남은 6시간" · 오늘부터 2주 막대 (하는 날 회색, 걸린 날 빗금, 오늘은 파란 테두리). 끝이 급한 순, 3개 넘으면 "N개 더 보기" (Views/HangingWorkList.swift)
- [x] 머리줄을 누르면 접힌다 (hangingWorkCollapsed). 줄을 누르면 그 일의 보기 시트
- [x] 새 문구 8개 · 24개 언어
- [ ] 맥 무지개 공방에도 같은 줄을 둘지
- [ ] 목록의 줄을 누르면 무지개 격자의 그 칸을 짚어 줄지

## ▶ 할 일 위젯 갱신 중 EXC_BAD_ACCESS (2026-12-14, 빌드 성공 · 다시 죽는지 실기기 확인 안 함 · 커밋 안 함)
- [x] TodoView 가 iCloud 원격 변경 알림을 뒤 스레드에서 받은 채 메인 컨텍스트를 fetch 하던 것 → 메인에서 받게 (TodoWidgetSync.refresh 에서 죽던 것)
- [x] 지워진 할 일을 붙잡은 볼륨 칩 · 제안 카드는 그리지 않는다
- [ ] 실기기에서 맥과 함께 켜 두고 다시 죽지 않는지 보기

## ▶ 아주 심플한 할 일 앱 + 새 일의 볼륨 제안 (2026-12-14, 아이폰 · 맥 빌드 성공 · 단위 8개 · UI 시험 2개 통과 · 맥은 손으로 안 봄 · 커밋 안 함)
- [x] 아이폰: 탭 막대에서 무지개 · 하루를 뺐다. 할 일 화면의 무지개 단추로 시트를 열고, 닫기 단추로 닫는다
- [x] 아이폰: 할 일 화면 아래의 개수 칩을 지웠다. 설정은 할 일 화면의 톱니 단추로 연다
- [x] 새 할 일을 적고 나면 걸리는 시간 칩 한 줄이 뜬다 (금방 · 30분 · 1시간 · 2시간 · 반나절 · 하루 종일). 고르지 않아도 된다
- [x] 1시간 이상이면 "이때 하면 어때요?" 카드에 날짜와 블록 그림이 뜬다. 하루 2시간까지 나누고, 이미 찬 날은 건너뛴다 (Shared/VolumePlanner.swift)
- [x] "이렇게 할게요"를 누르면 그 기간이 무지개에 그려지고, 고른 날만 '하는 날'이 된다 (아이폰 TodoEventBridge.drawRainbow(for:plan:), 맥 TodoPeriod.draw)
- [x] 맥: 창이 할 일 목록 하나로 시작한다. 시간표 · 요일 칸 · 무지개는 도구 막대의 '계획 보기' (⌘B)로 연다. ⌘1 · ⌘2도 계획을 함께 연다
- [x] 새 문구 번역: 아이폰 10개 · 맥 12개, 24개 언어
- [ ] 맥 화면을 직접 보고 확인 (할 일만 보는 창, 볼륨 칩, 제안 카드)
- [ ] 쪼개기(세부 단계)는 그대로다. 볼륨을 정한 일을 쪼갰을 때 단계마다 시간을 나눠 줄지 정하기
- [ ] 지금 사용자에게 무지개 탭이 사라진 것을 한 번 알리기 (새로 생긴 것)

## ▶ 맥: 오늘의 계획 → 할 일로 끌어 내리기 · 끌 때 그림자 (2026-12-14, 맥 빌드 성공 · 손으로 끌어 보진 않음 · 커밋 안 함)
- [x] 오늘의 계획 줄(`ReflectionRow`)을 끌 수 없었다 — 할 일 줄만 끌리게 (`ReflectionRowDrag`). 할 일 판은 블록을 받으면 이미 목록으로 되돌린다 (`returnToBacklog`, 카드 위에 놓아도)
- [x] 들리는 모습: 오늘의 계획 줄 · 언젠가 줄 · 주간 블록 칩도 할 일 카드와 같은 그림자 진 알약 (`DragPreviewCard`)
- [x] 언젠가 줄은 누르기가 끌기 안쪽이라 끌기가 시작되지 못했을 수 있다 — 순서 바꿈
- [ ] 맥에서 직접 끌어 보기: 오늘의 계획 → 할 일 판 빈 곳 / 카드 위, 언젠가 줄 → 시간표

## ▶ 디자인 시안을 조금씩: 1단계 무지개 칠하는 방식 (2026-12-14, 시뮬레이터 빌드 성공 · 커밋 안 함)
시안(앱 디자인 시안 ▸ 욕망의 무지개 '무지개는 빈자리에 뜬다')과 지금 앱이 너무 달라 조금씩 옮긴다. 첫 걸음은 색의 뜻만 뒤집기, 화면 짜임은 그대로.
- [x] 빈 칸 = 그 레인의 무지개색을 옅게, 하는 날 = 찬 자리 회색(#C9CBD3 / 어두울 때 #55575F), 걸려 있는 날 = 빗금 회색 (`RainbowInk`, `GridCell` · `EventLaneBlock` · `SpanFillBlock`)
- [x] 같은 레인 안 색 변형 · 시작/중간 진하기 차이 없앰 — 회색 한 가지, 둥근 모서리와 가르는 선으로 갈림
- [ ] 화면으로 다시 보기 — 찍을 때 다른 앱(세끼)의 카메라 권한 창이 덮었다
- [x] '진한 칸 · 옅은 칸' 글 다섯 곳: 문장 대신 견본 한 줄(`RainbowLegend` — 빈자리 · 하는 날 · 걸려 있는 날)로. 무지개 읽는 법 그림도 회색 · 빗금으로, 그 문단은 뺌. 설정 · 일정 추가 기간 아래도 견본만. 남은 글 셋은 한 줄로 줄여 24개 언어 (옛 키 7개 지움)
- [x] 회색 · 빗금은 새 디자인 `OpenSeats` 의 `Seat.taken` · `SeatHatch` 를 그대로 씀 (고대비 colorset 포함)
- [ ] 무지개 읽는 법 · 일정 추가 · 설정에서 견본이 어떻게 서는지 화면으로 보기
- [ ] 쓰던 분에게 색의 뜻이 바뀐 것을 첫 화면에서 한 번 알리기
- [ ] 다음 단계 후보: 오른쪽 '빈 시간' 숫자 · 오늘부터 7일 · 맥 무지개 공방 칠하기

## ▶ 맥 일간의 할 일: 오늘만 펼치고 나머지는 접힌 '언젠가' (2026-12-10, 맥 빌드 성공 · 화면 확인 안 함 · 커밋 안 함)
안 끝낸 할 일 16개 중 14개가 30일 넘게, 12개가 60일 넘게 묵어 있었다 — 다 카드로 늘어놓아 오늘 할 일이 안 보였다.
- [x] `BacklogSection.focusesToday` (일간 판만 켬, 주간은 그대로): 오늘 칸 = '바로' 표시 · 기한이 오늘이거나 지남 · 오늘 적은 것, 카드 그대로
- [x] 나머지는 '언젠가 N개 · 시간' 한 줄, 기본 접힘(접은 뜻 기억). 펼치면 카드가 아니라 **한 줄 목록**(`SomedayRow`) — 프로젝트 이름 한 줄 아래 최근 것부터, 30일 넘으면 'N일', 60일 넘으면 흐리게
- [x] 줄을 가리키면 ⚡︎ 오늘 하기(= '바로' 표시), 누르면 열기, 끌면 시간표로, 오른쪽 클릭 오늘 하기 · 열기 · 삭제
- [x] 새 문구 5개 25개 언어 (카탈로그는 커밋된 판 위에 얹어 스테이지 — 작업 트리의 Xcode 변경과 섞지 않음)
- [ ] 화면으로 확인 — 디버그 빌드는 진짜 스토어 · Development iCloud 를 열어서 안 띄웠다
- [ ] '바로' 표시는 날이 바뀌어도 남는다. 다 못 한 일을 다음 날 언젠가로 내릴지 정하기

## ▶ 'UI 시험 83863' 이 할 일에 서 있고, 지우면 죽던 것 (2026-12-10, 빌드 · 단위 58개 · UI 시험 2개 통과 · 커밋 안 함)
- [x] 원인 1 — 줄이 생긴 까닭: 아이폰 UI 시험(`CoreFlowUITests`)이 앱을 진짜 스토어로 띄워 'UI 시험 N' · '지우기 시험 N' 을 적고 안 지웠다. 맥은 `-uiTesting` 으로 메모리에서만 도는데 아이폰에는 그 갈래가 없었다
- [x] 원인 2 — 지우면 죽은 까닭: 아래 12-04 절의 밀어서 지우기 버그 (UICollectionView 줄 수 단언, 크래시 기록 `ScheduleDensityApp-2026-12-04-202307.ips` 1.2.3(44)). 고친 `f3ba940` 은 빌드 48 배포분보다 뒤라 **아직 안 나갔다**
- [x] `LaunchEnvironment.isUITesting` (→ `Services/WeekBlocksStore.swift` 맨 아래): 두 스토어를 메모리에서만 열고 iCloud · 백업 금고 · 할 일 안전망 · 맥 다리 · 위젯 · 공유 상자 · 사용 통계를 닫는다. UI 시험 둘 다 `-uiTesting` 을 넘긴다
- [x] 확인: 시험 뒤 시뮬레이터 디스크 스토어에 줄 0개. iPhone 18 Pro 시뮬레이터에 남아 있던 시험 줄 넷(UI 시험 83863 · 지우기 시험 83238 / 83294 / 84158)은 지금 코드로 앱에서 밀어 지움 — 안 죽음 (목록 · 단계 딸린 줄 · 완료한 것)
- [x] UI 시험이 적은 줄을 시험 끝에 스스로 밀어서 지운다 (`testAddTodoThenVisitRainbowAndSettings` 4단계) — `-uiTesting` 이 빠져도 남지 않게
- [x] 맥: 할 일 · 프로젝트 · 분류 · 블록이 통째로 두 벌 섰던 것 — 켜고 18초 뒤 다른 기기가 올린 한 벌이 iCloud 로 내려왔는데 겹친 것 정리(`dedupeAll`)는 켤 때 한 번뿐이었다. 원격 변경 뒤 20초 모아 한 번 더 돌게 (`StoreBootstrap.dedupeAfterRemoteChanges`). 이번 두 벌은 맥 앱을 다시 켜서 정리함 (할 일 117→64 · 블록 179→108)
- [x] 맥 할 일 카드의 지우기 X 를 못 누르던 것 — 카드 밖으로 튀어나와 있어 누르기 · 가리키기 영역(contentShape) 밖이었다. 카드 안쪽 모서리로, 누를 자리 26pt (`BacklogBlock`)

## ▶ 사용자 의견: 밀어서 지우면 죽는다 · 가운데 단계를 못 고친다 (2026-12-04, 시뮬레이터 UI 시험 통과 · 실기기 확인 안 함)
- [x] 밀어서 지우면 죽던 것 — `.onDelete` / `Button(role: .destructive)` 는 누르는 순간 목록이 줄을 먼저 빼는데, 우리는 그때 물어보기만 해서 줄 수가 어긋났다 (UICollectionView 단언 실패). 역할 없는 빨간 단추 `asksToDeleteOnSwipe` 하나로 (→ `Views/TodoDeletion.swift`)
- [x] 같은 꼴 전부: 할 일 목록 · 완료한 것 · 상세의 단계 · 시트의 세부 단계 · 공유 할 일 · 일정 목록 둘 · 분류 · 공유 나가기
- [x] 단계 줄을 누르면 고치는 시트가 열린다 — 전에는 왼쪽으로 밀어야만 열렸다 (`StepRow.onEdit`)
- [x] UI 시험 `testSwipeDeleteStepAndTodoDoesNotCrash` — 고치기 전에는 죽는 것을 재현, 고친 뒤 통과

## ▶ 추천을 눈에 띄게 (2026-12-01, 시뮬레이터 빌드 성공 · 실기기 확인 안 함 · 커밋 안 함)
- [x] 일정 추가의 '최적의 날짜 추천받기'를 기간 칸 바로 아래로 올림 — 맨 아래라 있는 줄 모르고 지나쳤다
- [x] 일정을 고칠 때도 추천이 보인다. 그때는 고치는 일정 자신의 몫을 빼고 셈한다 (`recommendScheduleSlots(excluding:)`)
- [x] 제목에서 어떤 일인지 짐작해 '이런 일은 이때' 한 줄 (`Shared/WorkKind.swift`, 맥과 같은 문장)
- [x] 맥: 블록 편집 창 '언제 하면 좋을까' · 툴바 '일정 조정 제안' (→ macOS/todo.md)

## ▶ 아이폰 · 맥 한 레코드로 합치기 점검 (2026-11-17, 맥 레포 `unify/rainbow-record` 기준)
맞는 것: 번들 ID(확장 포함) · 팀 · iCloud 컨테이너 · 인앱 상품 ID 전부 같음, 옛 맥앱 구매 표 읽기, 스토어 이름·부제 같음, 피드백 `appIdentifier`는 일부러 옛 값
- 참고: 맥엔 `gift.plus` 상품 없음 (맥에서 안 팔면 괜찮음)

## ▶ 아이폰 앱이 맥에서 뜨지 않게 (2026-11-17, 시뮬레이터 빌드 성공 · 커밋 안 함)
- [x] `SUPPORTS_MAC_DESIGNED_FOR_IPHONE_IPAD: NO` (+ visionOS 도 NO) — 맥에는 맥 앱(무지개 공방)이 따로 있다. Xcode 실행 대상에서 My Mac 이 사라진다
- [x] 맥 앱(../무지개공방) 번들 ID를 이쪽과 같은 `com.example.ScheduleDensityApp`으로 맞춤 (그쪽 todo.md 참고)


## ▶ 처음 온 사람: 움직이는 튜토리얼 + 할 일 하나로 시작 (2026-11-03, 빌드 · 단위/UI 시험 성공 · 실기기 확인 안 함 · 커밋 안 함)
- [x] `Views/FirstRunStart.swift` — 튜토리얼 세 장(타자 치듯 적힘 · 동그라미 눌러 끝냄 · 잠긴 기능이 풀림), 동작 줄이기면 멈춘 그림
- [x] 첫 실행 판정 `FirstRunGate`(앱 init 한 번): 실행 1회 · 온보딩/새 소식 흔적 없음 · 스토어 빔 → tutorial. 쓰던 사람은 full
- [x] 집중 모드: 탭 막대 없이 할 일 화면 하나, 결산 · 번개 안내 · 맥 팁 숨김, 빈 화면 가운데 '할 일 적기' 단추 하나
- [x] 세 줄 적거나 하나 끝내면 '모든 기능 열기' 줄, 왼쪽 위 '모든 기능'으로 언제든 열기. 위젯 · 딥링크로 다른 탭을 부르면 자동으로 열림
- [x] 23개 언어 17줄 (기능 이름은 기존 번역과 맞춤) · `FirstRunGateTests` 4개 통과
- [x] 설정 ▸ 일정 '처음 안내 다시 보기' — 그림만 다시 보고 기능은 안 잠근다
- [x] UI 시험 `FirstRunUITests`: 새로 설치 → 튜토리얼 3장 → 빈 줄 → 세 줄 → 열기 줄 → 탭 등장 → 다시 켜도 그대로 (통과)
- [x] 고침: 튜토리얼 덮개가 시스템에 걷혀도 '봤다'로 적던 것 — 이제 단추로만 넘어간다

## ▶ 앱 밖에서 타이머 · 15분 전 미리 보기 · 설정 자동 저장 (2026-10-28, 빌드 성공 · 실기기 확인 안 함 · 커밋 안 함)
사용자 의견 셋: "앱 밖에서 타이머를 킬 버튼" · "일정 15분 전에 타이머가 뜨면서 다음 일정" · "설정 변경 자동 저장"
- [x] 제어센터 '타이머 시작' 컨트롤 (`StartTimerControl` · `StartTimerControlIntent`, LiveActivityIntent라 앱을 안 연다). 잠금 화면·동작 버튼에도 놓인다
- [x] 설정 ▸ 타이머 '일정 15분 전에 띄우기' (iOS 26, 기본 끔) — 다음 일정 3개까지 실시간 현황을 예약 (`UpcomingTimer`)
- [x] 설정의 표시 기간·수면시간·토글 셋이 바꾸는 즉시 저장된다. '취소/저장' → '완료' 하나

## ▶ 1.1.13 — 요금제를 맥과 맞춘다 (2026-10-17, 빌드 성공 · 실기기 확인 안 함)
- [x] 페이월 연간 줄에 'N% 절약' 배지 · '월 … 꼴' (맥 PaywallView와 같은 셈, 맥 번역 22개 언어를 그대로 가져옴)
- [x] ProMark를 켤 때만 적던 것을 영수증이 바뀔 때마다 바로 고친다 (사기·복원·가족 공유·환불·만료) — 맥과 같이
- [x] 1.1.13 릴리즈노트 23개 언어

## ▶ 1.1.13 리젝 — 2.3.7 스크린샷의 가격 표기 (2026-10-17)
- [x] 원인: 6번째 스크린샷 `06-free`('본체는 값을 받지 않습니다' · '1주 무료 체험' · '평생'). 1~5장은 가격 문구 없음
- [x] `screenshots.html` · `render.mjs`에서 6번째 장을 빼고, 23개 언어 × 3개 크기의 `06-free.png` 69장 지움. README에 규칙 적어 둠

## ▶ 아이폰 듀오 대응 (2026-10-17, 듀오 시뮬레이터 빌드 성공 · `-FoldPretend` 세로 화면 확인 · 실기기 확인 안 함)
시안: https://claude.ai/artifact/N4LnKoVDVo8rPtAHQQfphT (욕망의 무지개 듀오 시안)
- [x] LeeoKit 3.21.0 Fold 모듈(클립키보드에서 옮김)로 올림 · 앱 루트 `.foldAware()` — 시트 · 알림창이 접힌 선을 비킨다
- [x] 할 일: 왼쪽 목록 | 오른쪽 고른 일의 단계. 아무것도 안 골랐으면 오른쪽에 오늘 하루 (`Views/FoldPanes.swift`)
- [x] 펴고 접어도 보던 할 일이 이어진다 (밀어 넣은 상세 ↔ 오른쪽 판)
- [x] 무지개: 왼쪽 격자 | 오른쪽 고른 날의 하루. 날짜를 눌러도 탭을 넘기지 않는다
- [x] 공유: 왼쪽 공유받은 일정 | 오른쪽 내 하루
- [x] 탭 막대 · 타이머 막대를 고르는 쪽 판 안에만. 펼치면 하루 탭은 무지개의 오른쪽 판이 된다

## ▶ 회차의 시작 시각 (2026-10-14, 빌드 성공 · 실기기 확인 안 함)
- [x] 공용 `RainbowSession.startHour`(맥 레포와 같은 파일). 시각은 맥에서 정하고, 여기서는 회차 보기 · 일간 상세에 시작~끝 시각으로 보인다

## ▶ 1.1.12 — 맥과 같은 유료화 (2026-10-13)
"같은 내용으로 욕망의 무지개도 1.1.12 준비해줘 유료화"
- [x] 이 앱은 9/30부터 Pro를 판다. 선(오늘을 사는 데 필요한 것 무료, 쌓인 것·밖으로 나가는 것 Pro)과
      문 앞에서만 여는 페이월은 맥 설계와 이미 같다 → 바꿀 것은 아래뿐
- [x] 페이월: "한 번 사면 맥 앱도 함께 Pro로 열립니다" (ProMark로 양쪽이 열린다는 것을 값 앞에서 말한다), 22개 언어
- [x] 1.1.12 릴리즈노트 23개 언어

## ▶ 장기 플랜의 회차 (2026-10-13, 빌드 성공 · 커밋 안 함 · 실기기 확인 안 함)
- [x] `Event.sessionsData`(공용 `RainbowSession`) — 있으면 그 날들만 진하게. 다리 · 지문 · 백업 · DataVault에 실음
- [x] 맥이 회차를 옮겨 적은 블록은 무지개에서 뺀다(`carriesSession`) — 같은 회차가 두 칸이 되지 않게
- [x] 편집기: 회차 목록 보기만(맥에서 고침) · 정보 줄 '회차 7개' · 하루 화면 상세에 그날 회차 이름 · 시간 · 메모
- [x] 🚢 CloudKit 스키마 — `CD_RainbowEvent`(sessionsData·repeatWeeks 포함 23칸)를 콘솔에서 만들어 Production 배포 (2026-10-13, 사람)

## ▶ 격주 · N주마다 무지개 일정 (2026-10-13, 맥·아이폰 빌드 성공 · 커밋 안 함 · 실기기 확인 안 함)
- [x] `Event.repeatWeeks` · 공용 `RainbowEvent.repeatWeeks` (1 = 매주). 시작일부터 7일씩 세어 그 주에만 요일이 선다 — 35일 패턴은 5주마다 처음으로 돌아가 격주가 어긋났다
- [x] 일정 편집기 '간단한 요일 선택'에 '반복'(매주 · 격주 · 3주마다 · 4주마다), 정보 줄에 '격주 화' 식으로
- [x] 다리(RainbowBridge) 복사 · 지문(매주는 글자에 안 넣어 옛 장부와 같다) · 백업 · DataVault
- [x] 옛 수동 CloudKit(`CloudKitManager`, 레코드 `Event`)에는 안 실었다 — Production에 없는 칸을 쓰면 저장이 실패한다

## ▶ 무지개 칸 = 하루 탭 (2026-10-13, 빌드 성공 · 커밋 안 함 · 실기기 확인 안 함)
- [x] 원인: 캘린더 반복 회의는 무지개에서 한 줄(첫 회차~마지막 회차)로 묶이는데, '종료일까지 이어 칠하기'가
      그 사이 안 열리는 날까지 옅게 칠해 레인을 채웠다. 회의가 취소·이동돼도 무지개는 꽉 찬 채, 하루 탭은 그 날 열리는 것만
- [x] `Event.carriesSpan` 한 기준: 이 앱에 적은 · 끝 있는 일정만 기간을 칠한다 (캘린더·맥 미러, 끝없는 반복은 하는 날만)
      `spansOn`이 이 기준을 따르므로 무지개 · 위젯 · 하루 탭 '매여 있는 줄'이 같은 답 / 레인 겹침도 같은 기준

## ▶ 캘린더에서 옮긴 일정 (2026-10-13, 빌드 성공 · 실기기 확인 안 함)
- [x] 맥이 가져온 블록이 캘린더보다 뒤처졌으면(같은 일정, 시작 시각이 다름) 하루 화면·무지개에서 뺀다 — 캘린더 줄이 새 시각에 선다
      캘린더를 비출 때(Pro + 고른 캘린더)만. 블록은 안 건드린다 — 맥이 옮기면 다시 선다

## ▶ 기기 넷(아이폰 2 · 아이맥 · 맥북)에서 무지개 일정 · 할 일이 두 벌 되거나 되살아나던 것 (2026-10-12, 빌드 성공 · 커밋 안 함 · 실기기 확인 안 함)
- [x] RainbowBridge: 두 폰이 이미 같은 일정을 갖고 저마다 사본을 세우면 서로의 사본을 새 일정으로 세워 두 벌 → 처음 보는 사본이
      **내 사본과 이어진 원본**과 같은 내용(또는 같은 할 일 기한)이면 uuid 작은 사본 하나로 잇고 진 사본 행은 표 없이 걷는다(6-0).
      장부 knownUUIDs에 올려 상대 폰이 3번으로 잠깐 되살려도 다시 세우지 않음 · 3번보다 먼저 해서 핑퐁 없음
- [x] 같은 할 일에 짝이 둘 넘으면 uuid 작은 것만 남기고 나머지 사본에 지움 표(7번) · TodoEventBridge.event(for:)/periodsByToken도 같은 쪽을 고름
- [x] 같은 uuid 행이 둘이면 지움 표 → 나중 updatedAt → 내용 순으로 고정해 고름 (기기마다 다른 행을 보던 것)
- [x] 동시 수정: '이 기기 것이 이긴다'는 틀린 말이었다(폰 둘이면 iCloud에 나중 닿은 쪽). 내가 올린 값이 덮일 때 RainbowBridge/Conflicts/에 JSON으로 떠 둠, 덮는 쪽도 저쪽 값을 떠 둠
- [x] 시간대: 사본 날짜를 읽을 때 '가장 가까운 0시'로(±12시간 안 차이는 같은 날). 저장 꼴(적은 기기의 0시)은 맥과 맞춰 그대로
- [x] 옛 수동 iCloud 일정 백업/복원 숨김 · 일정 저장 때 옛 CloudKit 레코드 올리기 멈춤 (`LegacyEventCloud.isRetired`, 코드는 남김)
- [x] TodoArchive 되돌리기: 지움 표('item:' 'category:') 있는 것과 그 단계는 빼고, 넣기 직전에 같은 토큰·uuid가 이미 있으면 뺌
- [x] 캘린더 미러: 맥의 새 블록 이름 `ext:<외부 id>|<시작 초>`도 알아봄 (옛 `<eventIdentifier>|<초>`도 그대로)
- [x] 시험: scratchpad bt — 두 폰 시뮬레이션 7가지(같은 일정 두 벌·경주·할 일 기한 둘·옛 두 벌·동시 수정·같은 uuid 두 행·시간대) 통과

## ▶ 맥 ↔ 아이폰 데이터를 합집합으로 (2026-10-12, 두 앱 빌드 성공 · 커밋 안 함 · 실기기 두 대 확인 안 함)
- [x] 원인: `TodoSharing.isVisible = isShared || isMine` 커튼이 남아, 상대 기기에서 `isShared=false`로 찍힌 줄을 숨겼다.
      아이폰은 결제했을 때만, 그것도 할 일만 `openMyItems` → 잠긴 채 적은 아이폰 줄은 맥에서 안 보였다
- [x] 두 앱 `isVisible` → 언제나 true (맥 WeekBlocks/TodoSharing.swift도 같이)
- [x] 아이폰 `openMyItems`: 결제와 상관없이 켤 때마다, 할 일·계획 블록·루틴 세 모델 (맥 `flipMine`과 같은 범위)
- [x] 무지개 일정을 맥과 함께 — `Event`(이 기기 유일본)는 그대로 두고 공용 스토어에 사본 `RainbowEvent`
      다리 `RainbowBridge`: 장부(Application Support/RainbowBridge/links.json)로 짝을 짓고 바뀐 쪽을 옮긴다
      맥에서 지운 것은 지우기 전에 RainbowBridge/Removed/에 JSON 백업 · 사본이 표 없이 사라지면 다시 세움 ·
      원본이 한꺼번에 사라지면(4개 넘게, 절반 넘게) 지움으로 보지 않고 사본에서 되살림 · 장부를 잃어도 같은 내용끼리 다시 이음
      시험 21개 통과 (scratchpad bridgetest: 양쪽 고치기·만들기·지우기·동시 수정·스토어 비움·장부 잃음·원본 통째 사라짐)
- [x] 금고 백업에 무지개 일정, CloudSchemaPrimer 표본에 RainbowEvent
- [x] 옛 수동 iCloud 일정 동기화(CloudKitManager '복원' 등) 정리 — 이제 맥과는 RainbowEvent로 오간다 (→ 아래 '기기 넷' 절, `LegacyEventCloud.isRetired`)
- [x] 할 일 목록: 다음 주 이후 주차의 안 한 할 일도 목록에 선다 (맥이 다음 주를 펴 놓고 적은 줄)
- [x] 루틴: 맥에서 그날만 뺀 고정 루틴을 하루 화면 종일 줄에 흐리게 '· 오늘은 뺌'으로 (맥의 유령 블록과 짝). 눌러서 상세
- [x] 캘린더: 맥이 가져온 **종일** 일정도 두 번 세지 않는다 (같은 날 · 같은 제목). 예전엔 시각 있는 것만 맞췄다
- [x] 새 문구 번역: "%@ · 오늘은 뺌", "맥에서 오늘은 뺀 루틴", "무지개 일정" (23개 언어)
- [x] 데이터 금고 시뮬레이터 확인: 1층 스토어 사본(update · update-events) · 2층 JSON 스냅숏(launch) 생김. 빈 스토어라 되살리기 창은 못 봄, iCloud Drive 3층은 확인 못 함

## ▶ 하루 화면: 일정을 눌러 상세 보기 (2026-10-12, 빌드 성공 · 커밋 안 함 · 시뮬레이터/실기기 확인 안 함)
- [x] 시계 위 알약을 누르면 뜨던 카드(제목·시각·타이머)에 적힌 것을 다 세움 (`DetailSubject`, `DetailLine`)
      계획 블록: 성공 기준 · 산출물 · 다음 첫 동작 · 회고 메모 · 루틴 안 · 캘린더에서 가져옴 / 루틴: 반복 · 실행 메모 · 실패할 장면 · 막는 법
      무지개 일정: 기간(끝없음) · 하루에 · 요일(5주 패턴) · 중요도 · 이어진 할 일 · 빼 둔 날 + **수정** 단추(AddEventView)
- [x] 종일 칩도 눌러서 같은 카드로
- [x] 적힌 것이 있으면 카드가 반쯤 서고 끌어 올려 다 읽음, 글은 선택해 복사 가능
- [x] 번역 23개 언어

## ▶ 데이터 금고 — 맥 '무지개 공방'과 같은 것 (2026-10-12, 빌드 성공 · 커밋 안 함 · 시뮬레이터/실기기 확인 안 함)
- [x] `DataVault.swift`·`VaultMonitor.swift`·`VaultViews.swift` — 맥과 같은 파일(머리말만 다름). 값의 모양이 같아 서로의 백업을 읽음
- [x] 공유 스토어(WeekBlocksTodos) 열기 전 파일 통째 사본 · 이 기기에만 있는 일정 스토어(default.store, v2)도 열기 전 사본
- [x] 켤 때 감시 시작(todoContainer) · 뒤로 갈 때 한 벌 · 무지개/할 일 위 되살리기 창 · 설정 '백업과 되살리기'(백업 파일 내보내기)
- [x] 미러 리셋이 옛 미러 파일을 지우던 것 → 금고로 옮김
- [x] 엔타이틀먼트: iCloud Documents + ubiquity 컨테이너 (출시 전 자동 서명으로 App ID에 켜지는지 확인)

## ▶ 하루를 무지개와 다른 탭으로 · 누르면 무슨 일정인지 보이게 (2026-10-12, 빌드 성공 · 시뮬레이터/실기기 확인 안 함)

- [x] 탭 줄: 할 일 · 무지개 · **하루**(새 탭, `DayTab`) · 공유. 하루 탭은 오늘에서 시작, 툴바 ‹ › 로 날 넘기기, 오늘이 아니면 '오늘' 단추
      무지개 칸을 눌러 뜨는 하루 시트는 그대로 둠 (닫기 단추 있음)
- [x] 겹친 일정이 나란히 서서 칸이 좁으면 제목이 아예 안 그려지던 것 — 문턱을 알약+44 → 알약+22로 낮추고, 키만큼 여러 줄·살짝 줄여 씀
- [x] 알약을 누르면 바로 타이머가 서던 것 → **일정 카드**(제목 전체·부제·시각·회고 표시)가 뜨고 타이머는 카드의 '타이머 시작'에서
- [x] 새 문구 4개(하루·타이머 시작·전날·다음 날) 23개 언어

## ▶ 하루 화면을 맥 일간 탭에 맞춤 (2026-10-01, 빌드 성공 · 시뮬레이터/실기기 확인 안 함)

- [x] **종일 줄** — 맥의 종일(-2)·배경 종일(-3) 블록이 아이폰에선 '시각 없음'으로 읽혀 시간대 근처 알약으로 박혀 있었다.
      `PlanBlock.isAllDay/isBackground`(계산값, 스키마 그대로) → 시계에서 빼고 머리 밑 '종일' 줄에 칩으로 (읽기 전용)
      타이머 '일정 고르기'·위젯에서도 같이 빠진다 (ScheduleClock이 같은 레이아웃을 씀)
- [x] 계획 블록 알약에 맥과 같은 아이콘 (`PlanBlock.symbol` — iconName 또는 createdAt FNV-1a, 목록 차례까지 같게)
- [x] 지난 일정 알약 saturation 0.25 · opacity 0.45 (맥 값), 빈 시간 다리도 지금 선 위쪽은 흐리게
- [x] '남는 시간' 알약: 못 들어간 일정이 있으면 빨강 + 느낌표 (맥 규칙)

## ▶ 타이머: 지금 겹친 일정끼리 바로 갈아타기 (2026-09-30, 빌드 성공 · 커밋함 · 시뮬레이터 확인 안 함)

- [x] 타이머 시트: 지금 겹친 일정이 둘 이상이면 고리 밑에 '지금 겹친 일정' 알약 줄 — 누르면 그 일정의 끝 시각까지 세기로 바꿈 (지금 것은 체크)
- [x] 타이머 줄 길게 누르기: '지금 겹친 일정으로 바꾸기' 메뉴
- [x] `ScheduleClock.overlapping` — 짧은 것부터 (current가 고르는 것이 맨 앞)

## ▶ 타이머: 셀 일정 고르기 · 다이나믹 아일랜드 켜고 끄기 (2026-09-29, 빌드 성공 · 커밋 안 함)

- [x] 타이머 시트에 '다른 일정 고르기'(세는 중이면 '다른 일정으로 바꾸기') → `TimerSlotPicker`: 지금 하는 중 · 다가올 일정(오늘~내일)
- [x] 시트의 아일랜드 스위치는 제목 바로 밑에 붙박음 (하프 모달에서도 처음부터 보이게)
- [x] 스위치 둘로 나눔: 설정 = 새 타이머 기본값(`showsLiveActivity`), 시트 = **이번 타이머만**(`showsLiveActivityThisTimer`, 스냅샷에 저장, 끝내면 기본값으로)
- [x] '켜져 있는데 안 보임' 고침: 시트 스위치는 '지금 떠 있나'를 말함(세는 것 없으면 꺼짐, 켜면 지금 일정으로 시작) ·
      걷힌 액티비티(쓸어 치움·시스템 종료)를 붙잡지 않음 · iOS 설정 '실시간 현황' 꺼짐이면 빨간 안내 · 요청 실패 로그
- [x] **아일랜드·잠금화면 숫자가 0:00에 서 있던 버그** — `Text(timerInterval: 끝...max(끝, 지금+1초))`로 폭 0 구간이었다.
      시작→끝으로 고치고, 끝을 지나면 staleDate(=끝 시각)로 시스템이 다시 그려 빨강 '+'로 올려 셈. 시뮬레이터 chronod 'reload: succeeded' 확인
- [x] **타이머 = 일정의 끝 시각(데드라인)까지.** 일시정지·끝내기·+5분·+10분·처음부터·'지금부터 따로 세기' 뺌.
      언제 켜든 끝 시각까지 셈(안 온 일정은 alreadyElapsed 음수), 끝난 일정은 안 켬, 데드라인 닿으면 저절로 stop.
      '+' 초과 세기 없앰(아일랜드는 '끝났습니다' 0:00, 위젯은 일정 기준으로 돌아감). 예전에 멈춰 둔 타이머는 복원 때 걷음
- [x] 설정 ▸ 타이머의 '지금 세는 타이머 끝내기'도 뺌 — 끝은 일정만 정한다
- [x] 시트의 아일랜드: 단추('감추기')가 거꾸로 읽혀 **밀어서 켜는 스위치 '다이나믹 아일랜드에서도 보기'**로 (켜짐 = 지금 떠 있음). 줄을 길게 누른 메뉴에도 같은 단추 (`TimerStarter.setIsland`)
- [x] 고리·막대를 **남은 만큼**(줄어드는 쪽)으로 — 9–18 회사 85분 남음에 고리가 84% 차 있어 '80% 남음'으로 읽혔다. 앱 줄·시트·위젯 모두
- [x] 타이머 시트 컴팩트: 작은 고리 + 옆 큰 숫자 가로 배치, '일정 고르기'는 내비 막대로, 시트 높이는 내용에 맞춤(.height 측정). 시뮬레이터 스크린샷 확인
- [x] `TaskTimer.showsLiveActivity` (UserDefaults `taskTimer.liveActivity`, 기본 켬) — 시트와 설정 ▸ 타이머에 같은 스위치, 켜고 끄면 곧바로 따름
- [x] ko/en 문자열 추가
- [x] 타이머 위젯 `TodoWidget/TimerWidget.swift` — 홈(소·중) + 잠금화면(원형·사각·한 줄). Pro 잠금은 다른 위젯과 같은 `.widget`
      앱이 App Group에 `timer-widget-snapshot.json`을 굽는다(`TimerWidgetSync`: 타이머 바뀔 때 · 일정 다시 읽을 때)
      세는 타이머 없으면 일정 기준 지금 것(겹치면 가장 짧은 것), 경계마다 타임라인 한 장. 누르면 `rainbow://timer` → 타이머 시트

## ▶ 타이머: 일정 한가운데서 켜면 전체 길이 중 지난 만큼이 흐른 채로 (2026-09-29, 빌드 성공 · 커밋 안 함)

- [x] `TimerStarter.start` — 90분 일정에 45분 남았을 때 45분 타이머가 아니라 90분 중 45분 진행된 타이머로 (`TaskTimer.start(alreadyElapsed:)`)
- [x] 타이머 시트 안내 문구 ko/en 교체

## ▶ 1.1.8 (17) 심사 거절 2.1(b) — iPad Air(iPadOS 27)에서 Rainbow Pro 구매 중 오류 (2026-09-29, 빌드 성공 · 커밋 안 함)

- [x] 원인 후보(코드): LeeoStore가 `product.purchase()`로 사서 결제 시트를 띄울 창을 StoreKit이 짐작 → 아이패드에서 빗나감
- [x] LeeoKit v3.13.0 `purchase(_:using:)` 추가·푸시. 페이월이 `@Environment(\.purchase)`를 넘긴다. 앱 최소 LeeoKit 3.13.0
- [x] 버전 1.1.8 (21) · 릴리즈 노트 1.1.8 (ko/en) · 결제/타이머 나눠 커밋 (2026-09-30)

### 1.1.8 (20)도 같은 이유로 거절 (2026-09-30) — 창 고치기가 실린 빌드였으니 이제 ASC 쪽을 의심
- [x] 페이월: 요금제를 못 불러오면 주황 경고 대신 요금제 칸에 '다시 불러오기' · 첫 조회 비면 1.5초 뒤 한 번 더 ·
      연간이 빠져 와도 있는 상품 중 맨 앞을 골라 결제 단추가 죽지 않게 (빌드 성공 · 커밋 안 함)
- [x] **진짜 원인**: 페이월이 청하는 연간·월간·평생 셋이 ASC에 **아예 없다**(있는 건 옛 `.pro` 하나, 승인됨).
      출시 빌드는 `sellsPro == false`라 페이월이 옛 `.pro` 하나만 세우게 했다 (`ProEntitlement.productIDs`).
      잠금 조건은 그대로 '샀는가' 하나. 구독 안내 문구는 구독을 팔 때만. 허브 `flag.isPaid`도 이제 나간다
- [x] 구독 사다리로 가기로 함 (9/30) → 출시 빌드 `sellsPro = true` (Release 빌드 성공 · 커밋함)

## ▶ 캘린더 연동 — 고른 캘린더를 무지개에 늘 비추기 (2026-09-28, 빌드 성공 · 커밋 안 함 · 시뮬레이터 확인 안 함)

- [x] `Services/CalendarMirror.swift` — 한 방향(캘린더 → 무지개), 복사 안 함, 스토어에 안 넣는 미러
      반복 일정은 한 줄(요일 + 안 열린 날은 제외일), 종일 일정 0시간(맥과 같음), 거절·취소한 일정은 뺌
      `EKEventStoreChanged` 들으면 다시 그림
- [x] `Views/CalendarMirrorView.swift` — 설정 '캘린더 연동'에서 캘린더별 스위치 (읽기 전용 구독 캘린더도 고를 수 있음)
- [x] Pro 잠금은 '가져오기'와 같은 `.calendarImport`. 잠기면 비추기도 멈춤
- [x] 미러 줄을 누르면 캘린더 앱의 그 날로 (`calshow:`), 길게 눌러도 수정·삭제 없음
- [x] `NSCalendarsFullAccessUsageDescription` 추가 (ko/en) — **iOS 17에서 이 키 없이 전체 접근을 요청하면 앱이 죽는다.**
      기존 '캘린더에서 가져오기'도 이 키가 없었다
- [x] 하루 화면: 캘린더 일정을 **적힌 시각 그대로** 세움 (`TimelineLayout` 1b 단계, 루틴 다음 · 계획 블록보다 먼저).
      짐작으로 놓는 것(시각 미지정 계획 · 무지개 일정)이 그 자리를 피해 감. 수면 접기에도 안 가려짐. 줄 색은 무지개와 한 벌
- [x] 맥이 '캘린더 가져오기'로 이미 블록에 옮겨 적은 회의는 안 비춤 (`PlannedCopies`: calendarEventID, 없으면 같은 날·같은 시작 분·같은 제목)
- [x] 시뮬레이터에서 켜서 죽지 않는 것까지만 확인

## ▶ 1.1.6 (16) 업로드함 (2026-09-28)

- [x] 버전 1.1.6 (16) · 릴리즈 노트(docs/RELEASE_NOTES.md) · Release 빌드 · App Store Connect 업로드

## ▶ 기간 없는 할 일도 오늘 무지개에 (2026-09-28, 빌드 성공 · 커밋 안 함 · 시뮬레이터 확인 안 함)

- [x] `TodoRainbowBundle` (TodoEventBridge.swift) — 안 끝낸 · 기간 없는 · 뿌리 할 일을 3개에 한 줄, 최대 3줄로 오늘 칸에
      (0~2개 없음 · 3~5개 1줄 · 6~8개 2줄 · 9개~ 3줄, 마지막 줄이 나머지를 다 든다). 이미 제 줄이 있는 할 일은 안 셈
- [x] `WeekBlocksStore.undatedOpenTodoHours` — 할 일 스토어에서 읽기. 단계 줄은 안 셈
- [x] 뷰모델 `fetchEvents`에 합침 → 무지개 · 주간 인사이트 · 위젯이 다 같이 본다
- [x] 할 일 스토어 저장(`ModelContext.didSave`)을 듣고 다시 셈. 자정 넘기면 캐시가 날짜로 갈림
- [x] 묶음 줄을 누르면 할 일 탭으로. 길게 눌러도 수정·삭제 메뉴 안 뜸
- [x] 문자열 "할 일 %lld개" ko/en(복수형)

## ▶ 무지개 개수에 '루틴 안' 계획도 센다 (2026-09-28, 빌드 성공 · 커밋 안 함)

- [x] `WeekBlocksStore.loadVisualEvents` — 루틴만 빼고 맥 계획은 '루틴 안' 블록까지 전부 무지개에 넣음
      (전에는 자유 시간을 안 깎는다고 뺐지만, 그날 해야 할 일인 건 같다)

## ▶ 익명 사용 통계를 기본 켬으로 (2026-09-27, 빌드 성공)

- [x] `UsageReporting.isEnabled` 기본 꺼짐 → 켬. 한 번도 안 만진 설치만 켬으로 읽고, 직접 끈 사람은 그대로
- [x] 하루 한 건 `app_open` (켤 때 · 앞으로 돌아올 때) — 허브 DAU · 잔존이 이걸로 센다
- [x] 통계 화면 스위치 밑 문구 "언제든 여기서 끄실 수 있습니다."
- [x] **배포 전 필수**: `docs/privacy.html` · `docs/en/privacy.html` — "기본 켜짐, 끌 수 있음"으로 고침 (9/28, dev에만 — Pages에 뜨려면 main 병합)

## ▶ 외국어 기기에서 한국어가 뜨던 것 (2026-09-26, 시뮬레이터 확인함 · 커밋 안 함)

- [x] 세 Info.plist `CFBundleDevelopmentRegion` = en (원래 $(DEVELOPMENT_LANGUAGE)=ko → 독일어 기기에 한국어)
- [x] 세 Info.plist `CFBundleLocalizations` = ko, en
- [x] 카탈로그에 ko 값 명시 1,079개 — 안 하면 ko.lproj가 안 생겨 **한국어 사용자에게 영어가 뜬다**
      (`scripts/fill-source-ko.py`, 새 문자열 넣은 뒤 한 번 돌릴 것)
- [x] 빠진 영어 번역 1개 (분석 동의 설명)
- [x] 시뮬레이터: ko→한국어 · de/en/ja→영어 확인
- [x] LeeoKit도 같은 세 가지 — `defaultLocalization: "en"` + ko 값 178개 + 테스트
- [x] LeeoKit v3.10.0 태그 (영어 fallback) · v3.11.0 태그 (`familyFeatured` — 짝을 맨 앞에)
- [x] 이 앱 LeeoKit 3.5.1 → 3.11.0 (pbxproj · project.yml · Package.resolved). 빌드 성공
- [x] 설정 '함께 쓰기' 섹션 — 맥 무지개 공방 소개 줄 + LeeoFamily 줄. Spec에 `familyID`·`familyFeatured = ["rainbow-mac"]`

## ▶ 맥 앱 안내 (2026-09-26, 빌드 성공 · 커밋 안 함 · 시뮬레이터 확인 안 함)

- [x] `Views/MacCompanionView.swift` — 맥 '무지개 공방' 소개 한 장 + `MacHandoffTip`(아이폰 전용, TodoTips.swift에 안 넣음)
- [x] 설정 '맥에서 정리하기' 섹션 → 소개 화면으로 밀어 넣기
- [x] 할 일 목록 맨 위 권유: 안 끝낸 할 일 8개 이상 · 루틴/계획(맥이 적는 것) 없음 · 번개 안내가 안 떠 있을 때
- [x] 넛지 둘 더 (`MacBlockStepTip` 할 일 상세, 덩어리 단계가 있을 때 · `MacBusyWeekTip` 무지개, 이레 중 사흘 이상 밀도 4+)
- [x] 설정 배지 — 무지개 탭 기어에 빨간 점 + 설정 줄에 '새로'. 맥 안 쓰고 소개 안 봤을 때만
- [x] 맥 사용 여부·소개 봤는지는 `MacCompanion`(UserDefaults)에 — 설정은 일정 스토어라 할 일 스토어를 못 봐서
- [x] 한국어·영어 문자열 25개

## ▶ 이어서 할 것 — 프로젝트 (2026-09-21 시작, 맥 먼저 · iOS는 멈춰 둠)

> **지금 상태 한 줄:** iOS 코드는 들어가 있고 **빌드는 성공**했지만 **커밋 안 함 · 시뮬레이터로
> 눌러 보지 않음.** 맥(WeekBlocks)을 먼저 마무리하기로 해서 여기서 멈췄다.
> 이어 받는 사람은 `git status`로 아래 파일들이 그대로 있는지부터 볼 것.

### 무엇인가
할 일을 **끝이 있는 일 단위**(테크맵, 1.2 출시 …)로 묶는다. **분류와 다른 축**이다 —
분류는 삶의 칸(업무·개인·건강)이라 끝나지 않고, 프로젝트는 끝난다. 할 일 하나가 '업무'이면서
'테크맵'일 수 있다. 맥에서는 이미 만들고·붙이고·목록이 프로젝트별로 묶여 보인다.

### 커밋 안 된 채 들어가 있는 것 (dev 브랜치 작업 트리)
| 파일 | 내용 |
|---|---|
| `Shared/BacklogCategory.swift` | 맨 아래 `@Model final class Project` — uuid·name·colorName·sortIndex·createdAt·isCompleted·completedAt. **맥 같은 파일과 글자 하나까지 같다**(주석의 앱 이름만 다름) |
| `Shared/BacklogItem.swift` | `var projectID: String? = nil` (Project.uuid). 단계(하위 줄)에는 안 적고 최상위 것을 따른다 |
| `Services/WeekBlocksStore.swift` | `schema`에 `Project.self` |
| `Services/CloudSchemaPrimer.swift` | 표본에 Project 하나(끝낸 것으로, completedAt까지) + `item.projectID` |
| `Views/TodoView.swift` | `@Query projects` · 줄 길게 누르기 → **프로젝트** 메뉴(없음/목록/새 프로젝트…) · 새 프로젝트 알림창(`newProjectFor`) · `TodoRow.project` — 줄 끝에 이름을 그 색으로(`.body`, 제목보다 먼저 줄어듦) |
| `Views/TodoDetailView.swift` | '이 할 일' 시트, 분류 아래 `projectPicker` + 새 프로젝트 알림창(시트 위에 붙어 있어야 뜬다) |
| `Localizable.xcstrings` | 6개 추가: 프로젝트 · 프로젝트 없음 · 새 프로젝트… · 새 프로젝트 · 프로젝트 이름 · 만들기 |
| `README.md` | '두 저장소를 함께 고쳐야 하는 것'에 `Project` 추가 |

⚠️ 이 카탈로그는 `json.dumps(indent=2, ensure_ascii=False) + "\n"`과 **바이트 단위로 같은** 모양이다
(맥 카탈로그는 Xcode 모양 `"key" : {` 라서 다르다). 손으로 고칠 때 이 모양을 지킬 것.

## 완료
- [x] 페이월 퍼널을 허브로 (2026-09-09) — LeeoKit 분석 싱크를 꽂았다
      "페이월과 피드백의 데이터 수집." 확인해 보니 **피드백은 이미 모이고 있었고**
      (설정 > 피드백 보내기 → `iCloud.com.Ysoup.FeedbackHub` 의 `Feedback` 레코드),
      **페이월만 한 줄도 안 남기고 있었다.** LeeoKit 은 이벤트 이름을 정해 두고
      (`LeeoEvent`) 실제 전송은 앱이 꽂는 싱크에 맡기는데, 이 앱은 계약에 싱크를
      선언한 적이 없어 `LeeoNoopAnalytics` 였다. 그래서 `UsageReporting.logIfAllowed`
      는 **아무도 안 부르는 죽은 함수**였다.
      - `UsageAnalytics.swift` 신설 — `ConsentedUsageAnalytics`.
        **동의를 먼저 묻고**, 이벤트 하나를 낱말 한 줄로 눌러 담아 `UsageEvent` 로 보낸다
        (`paywall_shown:widget`, `purchase_failed:cancelled`, `purchase_restore_empty` …).
        허브의 이벤트 레코드는 이름 한 칸뿐이라 **가르는 값 하나만** 뒤에 붙인다.
        상품 ID 는 안 붙인다 — 파는 게 하나뿐이라 언제나 같은 값이다
      - `ScheduleDensityApp.init` 에서 `LeeoAnalyticsCenter.register` 한 줄.
        ⚠️ **`LeeoKit.bootstrap(_:)` 은 안 쓴다.** 그 한 줄이 편하긴 한데 크래시 진단
        (MetricKit)과 사용현황 스냅샷을 **동의와 무관하게** 켜 버린다. 이 앱은
        "켜야만 나간다"고 써 붙인 앱이다
      - `PaywallView` 는 뜰 때 `paywallShown(reason:)` — reason 은 막혀 들어온 기능 키다.
        위젯 때문에 온 사람과 통계 때문에 온 사람을 뭉쳐 세면 "안 팔린다"만 남는다
      - `PurchaseManager` 는 갈래마다 남긴다 — 시작·완료·취소·승인 대기·오류·복원.
        오류 문구 자체는 안 보낸다(사람이 읽는 말이라 뭐가 섞였을지 모른다)
      - 계약의 `monetization` 이 아직 `.free` 였다. 1.1.0부터 실제로 파는데 계약만
        옛말을 하고 있었다 → `.freemium`. 잠기는 목록은 `ProFeature.sold` 에서 받아 온다
      - 문구를 실제와 맞췄다: privacy.html 6항(ko·en, 최종 업데이트 2026-09-09),
        사용 통계 화면의 "보내는 것은 이 화면의 **숫자뿐**" → 페이월 사건도 나간다고 고쳤다.
        **결제 수단·영수증·금액은 안 나간다**를 '보내지 않는 것'에 새로 적었다
      - ⚠️ CloudKit Dashboard 에 `UsageEvent` 레코드 타입이 **Production 에 배포되어
        있어야** 실제로 쌓인다. 그동안 이벤트를 한 번도 안 보냈으므로 개발 환경에서도
        아직 자동 생성이 안 됐을 수 있다
      - ⚠️ App Store Connect 개인정보 라벨의 '선택적 사용 데이터'에 **구매 관련 상호작용**이
        포함되도록 손봐야 한다
      - 남은 것: `feedback_submitted` 는 아직 못 남긴다. `LeeoFeedbackView` 가 보낸 뒤
        알려 주는 자리(콜백)가 없어서, 앱에서는 그 순간을 알 길이 없다. LeeoKit 쪽에
        발화를 넣어야 한다(다른 앱들도 같이 얻는다). 다만 **보낸 피드백 자체는 이미
        허브의 `Feedback` 레코드로 세어진다** — 못 세는 건 '열었다가 안 보낸 사람'뿐이다

- [x] 맥 계획표에 쓰는 길을 아예 없앰 (2026-09-03)
      "아이폰에서 만든 것은 맥에서 할 일에만 들어가고 어디에도 배정하지 말 것."
      확인해 보니 **이미 아무도 안 부르는 죽은 코드**였다(2026-08에 뜻이 틀려서 걷어냄).
      그래도 남겨 두면 다시 불리는 자리가 되므로 지웠다:
      `syncToday` / `assign` / `unassign` / `autoAssignedTitles` / `timeBand`.
      - 남은 것은 `titlesAssigned` 하나 — **읽기 전용**이고 위젯이 쓴다
      - 폰에서 적은 것은 맥의 `BacklogItem` 목록에만 들어간다. 어느 칸에 놓을지는
        맥에서 사람이 정한다
      - ⚠️ 다시 열더라도 **제목으로 맞추지 말 것.** PlanBlock 에 dragToken 같은
        안정적인 열쇠가 실린 뒤에 연다 — 제목으로 맞추면 맥에서 손으로 만든 블록을
        건드린다(전에 실제로 지웠다)

- [x] 사용 통계 — 앱 안에서 보고, 켜야만 나간다 (2026-09-03)
      "왜 사용 데이터 수집해서 통계로 안 보내?" → **안 하고 있던 게 아니라 안 하겠다고
      써 붙여 둔 상태였다** (privacy.html: "수집하거나 전송하지 않습니다").
      그리고 LeeoKit 에 `Usage/LeeoUsageReporter`·`LeeoUsageStatsView` 가 이미 있는데
      이 앱만 안 붙이고 있었다(`registerLaunch()` 만 부르고 report 는 안 했다).
      - `UsageDiary` — 앱을 연 **날짜만** App Group 에 적는다. 연속 일수·최근 30일
      - `UsageStats` — 꾸준함 / 쪼개기 습관 / 완주율 / 어디에 시간이 갔나
        `metrics` 는 **숫자만** 낸다. 분류 이름조차 안 보낸다(직접 지은 이름이라 사생활)
      - `UsageReporting` — 동의 스위치. **기본 꺼짐.** 끄면 적어 둔 날짜도 함께 버린다
      - `UsageStatsView` — 설정 > 사용 통계. **무료다** — 안에 동의 토글이 있는데
        페이월 뒤에 두면 돈 낸 사람에게만 동의를 묻는 꼴이 된다
      - privacy.html 6항 신설, 최종 업데이트 2026-09-03
      - ⚠️ App Store Connect 개인정보 라벨도 같이 고쳐야 한다 (선택적 사용 데이터)
      - ⚠️ CloudKit Dashboard 에 UsageSnapshot / UsageEvent 레코드 타입을
        Production 에 배포해야 실제로 쌓인다

- [x] 이름을 '무지개 Pro'로 (2026-09-03) — 설정·페이월·위젯 잠금 문구·Products.storekit
      ⚠️ App Store Connect 의 앱 내 구입 **표시 이름도 같이 바꿔야** 실제 결제 시트와
         앱 안의 말이 일치한다. 코드만으로는 안 된다.

- [x] `openMyItems` 가 전환에서만 돌던 것 (2026-09-03)
      `.onChange(of: purchases.isUnlocked)` 하나에만 걸려 있었다. 다른 기기에서 샀거나,
      지웠다 다시 깔았거나, 개발 빌드(`unlockedInDebug`)면 앱이 **이미 열린 채로 떠서**
      전환이 안 일어난다 → 잠겨 있을 때 적어 둔 줄이 영영 `isShared` 도장을 못 받고,
      그러면 맥에서 안 보인다. 켤 때도 한 번 부르게 했다(비어 있으면 무일).

- [x] 할 일 삭제 — 묻고, 딸린 것까지 함께 (2026-09-03)
      **"지웠는데 계속 나온다"의 범인.** 지우는 자리가 넷인데 하는 일이 다 달랐다:
        목록 스와이프        하위 단계 O  무지개 줄 O  확인 X
        길게 눌러 '삭제'     하위 단계 X  무지개 줄 X  확인 X  ← 여기
        상세의 스와이프      하위 단계 O  무지개 줄 X  확인 X
        완료 목록 스와이프    하위 단계 O  무지개 줄 X  확인 X
      메뉴의 '삭제'는 `context.delete(item)` 한 줄이라 하위 단계가 고아로 남고
      무지개에 그어 둔 Event 도 그대로 남았다. 그 Event 는 iOS 쪽 일정 스토어에만
      있어서 **맥에는 안 보이고 아이폰에만 보인다** — 사용자가 말한 그 증상이다.
      - `TodoDeletion.swift` 신설. 네 자리가 전부 이 한 함수를 지난다.
        무지개 줄 먼저, 할 일은 그 다음 (일정 삭제와 같은 순서)
      - 물음은 세어서 말한다 — "단계 3개도 함께 지웁니다 / 무지개 줄도 없어집니다"
      - `TodoEventBridge.clearRainbow`를 async + Result 로. 못 지웠으면 그 사실이
        올라온다. 조용히 삼키면 지운 줄 알았던 것이 무지개에 남는다
      - ⚠️ 이미 생긴 고아 Event 는 이 수정으로 안 사라진다. 일정 관리에서 지워야 한다

- [x] 일정 삭제 — 묻고 나서, 클라우드까지 (2026-09-03)
      전에는 스와이프 두 곳이 **묻지도 않고 지웠고**, iCloud 삭제는 실패해도 조용했다.
      `deleteEventFromCloudKit`이 동기화 꺼짐·iCloud 못 닿음·recordName 없음 세 경우에
      말없이 건너뛰는데, 로컬 삭제는 그와 무관하게 진행됐다 → 좀비 레코드가 남아
      다음 동기화에 되살아난다.
      - `EventDeletion.swift` 신설. 무슨 일이 벌어지는지(`bothSides`/`localOnly`/
        `syncOff`/`unreachable`)와 문구, `.confirmsEventDeletion` 모디파이어를 한 곳에
      - `ScheduleViewModel.deleteEvent`를 async 로. **iCloud 먼저, 이 기기는 그 다음.**
        저쪽이 실패하면 로컬도 안 지운다 — 순서가 이 함수의 전부다
      - `unreachable`이면 아예 막는다. 지워도 되살아나는 것은 삭제가 아니다
      - `CKError.unknownItem`은 성공으로 친다. 다른 기기가 먼저 지운 것을 실패로 읽으면
        이쪽에서는 영영 못 지우는 줄이 남는다
      - 지우는 자리 여섯 곳(관리 스와이프·하루 스와이프·길게 누르기·편집 화면·
        관리 전체삭제·설정 전체삭제)이 전부 같은 물음을 쓴다
      - `TodoEventBridge.clearRainbow`만 안 묻는다. 할 일 쪽에서 이미 답한 뒤라 잔소리다

- [x] 죽은 잠금 게이트 걷어내기 (2026-09-03) — `TodoAccess.canEdit` 폐기
      0a03eec가 canEdit을 항상 참으로 바꿔 두고 "지우는 것은 한 번에 하라"고 남긴 것을 지운다.
      - TodoView·TodoDetailView·DoneTodosView·TodoShareIntake의 `if canEdit` 40여 곳 제거.
        전부 열린 쪽으로만 흐르던 자리라 동작은 그대로다
      - `pendingSharedCount` 삭제 — 상자는 이제 늘 비워지므로 항상 0이었다
      - `editingPaywall`은 TodoView에만 남는다. 거기서만 살아 있는 길
        (건너가기 안내 줄 → 페이월)이고, 나머지 둘에서는 죽은 상태였다
      - TodoAccess 머리말이 아직 "선을 '적기'에 그었다"고 말하고 있어 다시 썼다

- [x] 유예(grandfather) 폐기 — 열림/잠김의 조건은 '샀는가' 하나 (2026-09-03)
      무료였던 앱이 유료가 된 것뿐이다. '쓰던 사람인가'라는 두 번째 질문을 없앤다.
      - 그 질문의 자격을 **로컬 데이터 개수**로 추측했는데, 할 일 스토어가 CloudKit
        미러(`WeekBlocksStore.sharedContainer`)라 동기화 타이밍이 결제 여부를 흔들었다.
        판정은 한 번뿐이고 도장을 먼저 찍어서, 한 번 어긋나면 되돌릴 길도 없었다
      - `ProEntitlement`: `grandfatheredKey`·`grandfatherCheckedKey`·
        `grandfathersExistingUsers`·`grandfatherIfNeeded`·`isGrandfathered` 삭제.
        `isUnlocked`는 `pro.purchased` 한 줄만 본다
      - `PurchaseManager.grandfatherIfNeeded` 삭제
      - `ScheduleDensityApp.grandfatherExistingUserIfNeeded` 삭제,
        `.task`는 `refresh()` 하나만 부른다
      - `SettingsView`: '쓰던 분이라…' 문구 삭제
      - ⚠️ **이미 1.1.0을 켜서 유예를 받은 사람은 이 업데이트로 잠긴다.** 알고 버린 것이다
      - 리베이스로 '파는 것은 건너가기다'(0a03eec) 위에 얹었다. 그쪽이 `sellsEditing`을
        폐기하고 `ProEntitlement.sellsSync`로 옮겼으므로, 유예 폐기는 그 위에서 그대로 선다

- [x] 잠금의 진실을 한 벌로 합침 (2026-09-03) — "적기는 되는데 설정은 '무료 버전'"
      증상: 실시간으로 App Group을 읽는 쪽(`TodoAccess.canEdit`, 위젯 3종)은 열려 있는데
      캐시를 읽는 쪽(설정 라벨·일정 통계·캘린더 가져오기·공유 탭·회수 장부)만 잠긴 채였다.
      원인: `PurchaseManager.isUnlocked`가 싱글턴 생성 때 한 번 읽고 캐시하는 저장 프로퍼티였다.
      유예(grandfather)는 앱이 뜬 **뒤** `.task`에서 켜지고, 캐시를 고치는 `apply`는
      `refresh()`의 `Transaction.currentEntitlements` 조회가 끝나야 불린다.
      그 조회가 늦으면(망이 느리거나 App Store에 못 닿으면) 그 실행 내내 캐시만 낡은 채 남는다.
      - `PurchaseManager.isUnlocked`를 계산 프로퍼티로 — `ProEntitlement.isUnlocked`를 그대로 비춘다.
        `access(keyPath:)`로 관찰을 걸고, 값이 실제로 바뀔 때만 `withMutation`으로 알린다
      - `mutatingEntitlement(_:)` 신설: App Group의 한 줄을 고치는 일은 전부 여기를 지난다.
        위젯 새로 그리기도 여기로 모았다
      - `PurchaseManager.grandfatherIfNeeded(hasExistingData:)` 신설.
        `ScheduleDensityApp`이 `ProEntitlement`를 직접 부르지 않고 이쪽을 거친다 —
        직접 부르면 화면에 알려 줄 사람이 없어 그 어긋남이 그대로 돌아온다
      - `ProEntitlement`의 두 쓰기 함수에 "PurchaseManager만 부른다" 경고 주석

- [x] '적기' 판매 개시 — `TodoAccess.sellsEditing` = true (2026-09-02, 1.1.0)
      - 이번 버전부터 실제로 판다. 안 산 기기는 읽기 전용, 잠기는 것 6가지
      - 유예(`grandfathersExistingUsers = true`)와 반드시 함께 켜져 있어야 한다 —
        끄면 1.0.9까지 무료로 적던 사람들이 이 업데이트로 못 적게 된다
      - `ProFeature.sold` 신설(TodoAccess.swift): 페이월·설정이 `allCases`가 아니라
        '오늘 파는 것'을 읽는다. 스위치 하나로 5↔6이 저절로 바뀐다

- [x] 잠금이 새던 자리 전부 막음 (2024 판매 개시에 딸림) — **읽기 전용으로 통일**
      기준: `canEdit`의 정의가 "적고 **고칠** 수 있는가"이고 완료 표시가 이미 잠겨 있었다.
      들어가서 **보는 길은 열어 둔다** (더 쪼개기, 쪼개기 도우미, 완료 목록 보기).
      - TodoView: 줄 눌러 완료/되돌리기(advance), 길게 눌러 뜨는 메뉴(itemMenu — 데드라인·
        '바로' 표시·무지개에서 빼기·되돌리기·분류·삭제), '무지개에 걸려 있는 일' 누르면
        새 할 일 생기던 것
      - TodoDetailView: 요약 카드 → 설정 시트(이름·시간·기간·분류), 단계 완료 토글,
        스와이프 삭제·이름, 순서 위/아래, 끌어 옮기기, 단계 적는 빈 줄, 접근성 동작
      - DoneTodosView: 통째로 열려 있었다 — 눌러 되돌리기, 밀어 지우기
      - 제어센터 '할 일 적기': 죽은 버튼이던 것 → 페이월
      - 공유 시트: `TodoShareIntake.drain`이 잠기면 **상자를 비우지 않는다**.
        `TodoShareInbox.pendingCount()` 신설, 잠금 안내에 "공유로 받아 둔 N개가
        기다리고 있습니다" 한 줄 — 조용히 버리면 공유가 고장 난 것으로 읽힌다

- [x] 공유(가족) 할 일도 같은 규칙으로 잠금 — **결제 안 하면 공유 못 한다**
      - 잠금: 공유 시작, 초대 링크 보내기, 목록 체크(toggle), 삭제, 적는 빈 줄
      - 열어 둠: 목록 보기, **공유 중지·나가기** — 값을 안 냈다고 이미 시작한 공유에서
        빠져나오지 못하면 그건 가두는 것이다
      - 잠긴 안내 줄(`readOnlyNotice`)을 두 목록이 함께 쓴다. 다만 내 목록에서만 뜻이 있는
        숫자(받은 상자·안 보이는 줄)는 `showsMyListCounts: false`로 끈다
      - 빈 화면 문구도 갈랐다: 잠기면 "초대하세요" 대신 "참여하는 것은 그대로 됩니다"

  잠금 규칙 한 줄: **보는 것과 빠져나오는 것은 되고, 적고 고치고 넓히는 것은 안 된다.**
  (위젯·일정 공유 탭은 원래부터 `purchases.isUnlocked`로 잠겨 있어 손대지 않았다)
- [x] 설정 맨 위에 "내 버전" 표시 (2026-09-02)
      - 무료인지 열려 있는지를 설정 첫 줄에서 답한다. 전에는 이 상태가 설정 바닥에 있어
        끝까지 내려가야 알 수 있었다 — 기존 '모두 열기' 섹션을 통째로 맨 위로 옮겼다.
      - 잠김: 자물쇠 + "무료 버전" + "무지개·쪼개기·두 질문·단계 순서는 그대로 쓰십니다,
        곁다리 N가지가 잠겨 있습니다" (N은 `ProFeature.allCases.count`에서 읽는다)
      - 열림: 초록 도장 + "모두 열림" + 산 것인지(`한 번 사서`) 유예인지(`쓰던 분이라`) 구분
      - 잠긴 기능 목록을 손으로 적던 것을 `ProFeature.allCases`에서 읽게 바꿈 —
        전에는 다섯 개만 적혀 있어 나중에 들어온 '이 기기에서 적기'가 빠져 있었다
- [x] 빌드 지뢰 제거 — `project.yml`의 `excludes` 목록 폐기 (2026-09-02)
      - 배경: 깨진 화면 5개를 타깃 소스에서 제외해 숨겨둔 상태였다. 빌드는 통과했지만
        제외 목록이 유일한 방어선이라, 재생성이나 파일 추가 한 번이면 11개 에러가 터졌다.
      - 삭제(대체돼 죽은 화면): `InsightCardsView.swift`(TimelineDensityView 1769~과 100% 동일),
        `WeekView.swift`(삭제된 `EventInstance`/`TimeSlot`에 의존),
        `RecommendationView.swift`(삭제된 `Recommendation` 타입 의존 — 추천 UI는 AddEventView로 옮겨감)
      - 수정 후 타깃 복귀: `DensityChartView.swift`(`getDensityData()` → `getAllDensityData()`),
        `WeekDensityView.swift`(`getWeekDensityData()` → `weekDensity()`, 중복 `EventListCard` 제거)
      - 두 파일에서 지역 `Color(hex:)` 재선언 제거 → `Shared/ColorHex.swift` 한 곳으로 통일
      - 경고 0으로: EventKit `.authorized`(iOS 17 deprecated) → `.fullAccess`,
        존재하지 않는 애셋을 가리키던 `ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME` 제거
      - 검증: Debug 시뮬레이터 / Release 실기기 / 서명 아카이브 모두 에러·경고 0
- [x] WeekBlocks 소스를 `WeekBlocks/` 폴더로 흡수
- [x] `ScheduleDensityApp.xcodeproj`에 macOS 타깃 `WeekBlocks` 추가
- [x] WeekBlocks 타깃에 macOS 빌드 설정(SDKROOT/배포타깃) 오버라이드
- [x] 두 타깃 모두 빌드 성공 검증 (iOS / macOS)
- [x] 명명 전면 통일: macOS 번들 ID `com.devkoan.ScheduleDensityApp`, 표시이름 `ScheduleDensity`
- [x] WeekBlocks iCloud(CloudKit) 연동: 공유 컨테이너 `iCloud.com.devkoan.ScheduleDensity`
      (entitlements + SwiftData `cloudKitDatabase: .private(...)`, 빌드/서명 검증, 컨테이너 자동 등록됨)
- [x] iOS 기준 디자인 통일 (표시이름 "무지개 공방")
      - 컬러: `Theme.swift` 신설 — iOS laneColors와 동일한 7색 무지개 hex 팔레트 + `Color(hex:)` + 밀도 색 스케일
      - `paletteColor`/`routineColorOptions`를 iOS 시스템 색 hex로 통일, AccentColor = 시스템 블루 #007AFF
      - 톤: 전 UI 반말 → iOS 존댓말로 통일 (ContentView/BlockEditor/ConcretenessChecker/Backlog/Reflection/Routines)
      - UX: 툴바에 설정(gearshape)·더보기(ellipsis.circle: 루틴 추가/샘플/전체 삭제) 추가, `SettingsView` 신설(iOS Form/Section 미러링)

- [x] 고정 루틴 워크플로 강제 (macOS)
      - 고정 루틴 추가 시 주간 그리드에 자동 배치 (`onChange(routines.count)` → 즉시 occurrence 시딩)
      - 고정 루틴 삭제 잠금: RoutineRow 휴지통 → 잠금 아이콘, 편집기 삭제 버튼 숨김 (이름·요일 편집은 가능)
      - 게이트: 고정 루틴이 하나라도 있어야 백로그·계획 블록 추가 가능 (없으면 잠금 + 안내)
      - 레이아웃: 루틴 섹션을 그리드/백로그 위로 이동 (루틴 먼저 → 계획 흐름)
- [x] 요일별 하루 24시간 타임라인 (`DayTimelineView.swift`)
      - 7요일 가로 막대 + 0/6/12/18/24 축, 시간 격자(24칸)
      - 고정 루틴 정확한 시각 배치(자정 넘김 분할), 계획 블록은 시간대 빈 구간 패킹
      - 요일별 "자유 Xh"(초과 시 빨강) 표시
      - 절대 겹침 없음: 통합 그리디 패킹(루틴+계획 모두 통째로, 빈 구간에만 배치, 시각은 근사치)
- [x] 주간 쿼터 자동 계산 표시 (일 평균 + 회당)
      - Routine에 `sessionsPerDay`(하루 횟수) 추가, `dailyQuotaHours` + `formatDuration` 헬퍼
      - scheduleDescription: "주 17.5h · 일 평균 2시간 30분 · 회당 약 50분"
      - 편집기에 하루 횟수 스테퍼 + 실시간 계산 미리보기, 기본 식사 시드 = 3회

- [x] 백로그 주(week) 단위 재구성
      - BacklogItem에 weekStartDate 추가, 메인 백로그는 "이번 주"만 표시
      - "전체 백로그" 시트(AllBacklogView): 주별 그룹, 지난 주 미완료 → "이번 주로 가져오기", 헤더에 이월 개수 배지
      - "할 일 작성" 시트(BacklogComposerView): TODO식 입력(Enter 연속 추가), 행별 카테고리·시간 편집, 카테고리 관리 포함
      - 메인의 인라인 빠른추가 바 제거(동선 단축)

- [x] App Store 심사 Guideline 4(Design) 대응 — 창 닫은 뒤 다시 열기 (macOS)
      - `WeekBlocksApp.swift`: `WindowGroup` → `Window("무지개 공방", id: "main")` 단일 창 씬으로 교체
      - 윈도우 메뉴에 "무지개 공방" 항목이 자동 등록되어 창을 닫아도 메뉴/Dock 클릭으로 재오픈 가능
      - macOS 빌드 검증 완료

- [x] WeekBlocks 지원 페이지 제작 + GitHub Pages 배포
      - `docs/index.html`: 기능/사용법/FAQ/개인정보/문의 (무지개 팔레트·존댓말)
      - Pages 소스 = main `/docs`, URL https://m1zz.github.io/ScheduleDensity/
      - README(main·dev)에 지원 페이지 링크 추가

## 완료 (2026-07-08)
- [x] iOS 앱(ScheduleDensityApp)도 같은 공유 컨테이너로 iCloud 연동
      - entitlements `iCloud.com.devkoan.ScheduleDensity` + Background Modes(Remote notifications)
      - WeekBlocks 모델 6종을 iOS 타깃에 공유 컴파일, `cloudKitDatabase: .private(...)`
      - Event는 별도 로컬 전용 ModelConfiguration으로 유지 (CloudKit 미적용 — 기존 데이터 그대로)
- [x] iOS에 '할 일' 탭 추가 — 간단 Todo(내 할 일: 맥 백로그와 동기화, isCompleted 체크)
      - Event 스토어·WeekBlocksStore 미러와 분리된 별도 컨테이너("WeekBlocksTodos", BacklogItem·BacklogCategory만 CloudKit private)
- [x] 가족 공유 — CloudKit 커스텀 존("FamilyTodos") + 존 전체 CKShare
      - `FamilyShareStore.swift`(공용): 소유자=개인 DB, 참가자=공유 DB, 초대 링크(publicPermission .readWrite)
      - iOS: 할 일 탭 안 '가족' 세그먼트 / macOS: '가족 할 일' 섹션
      - 초대 수락: iOS SceneDelegate·macOS NSApplicationDelegate + `CKSharingSupported`
      - ⚠️ 프로덕션 배포 전 CloudKit Console에서 스키마 deploy 필요 (BacklogItem 새 필드 + FamilyTodo 레코드 타입)
- [x] 일정 공유(가족 공유와 별개, 사람 대 사람) — CloudKit 커스텀 존("SharedSchedule") + 존 전체 CKShare(읽기 전용)
      - `ScheduleShareStore.swift`: 내보내기=내 개인 DB 존에 Event 미러(전량 교체 publish), publicPermission `.readOnly`
      - 받기=공유 DB의 여러 존을 사람별로 묶어 읽기 전용 표시(`sharedWithMe`), 여러 명에게서 동시에 받기 가능
      - iOS: 새 '공유' 탭(`ScheduleShareView`) — 내 일정 공유/링크 보내기/업데이트/중지 + 공유받은 일정 사람별 조회
      - 초대 수락: SceneDelegate가 존 이름으로 라우팅(SharedSchedule→일정, FamilyTodos→할 일)
      - ⚠️ 프로덕션 배포 전 CloudKit Console에서 SharedEvent 레코드 타입 + SharedSchedule 존 스키마 deploy 필요
- [x] iCloud 컨테이너 통일 — Event 백업/복원(`CloudKitManager`)을 placeholder 컨테이너
      `iCloud.com.example.ScheduleDensityApp` → 메인 `iCloud.com.devkoan.ScheduleDensity`로 이전
      - entitlements에서 example 컨테이너 제거(더 이상 참조 없음)
      - 구 컨테이너 Event 백업은 `LegacyBackupMigrator`(일회성)가 앱 시작 시 새 컨테이너로 복사
- [x] 일회성 마이그레이션 — `LegacyBackupMigrator.swift`
      - example 컨테이너의 Event 레코드를 devkoan으로 복사(제목+시작+종료 키로 중복 방지, 성공 시 플래그로 재실행 차단)
      - 읽기 위해 entitlements에 example 컨테이너 **임시 재추가**(주석 표시)
      - ⚠️ DEPRECATE 예정: 파일 상단 체크리스트대로 파일·앱 시작 호출·example entitlement 제거

- [x] 번들 ID 실제 도메인으로 정리: `com.example.ScheduleDensityApp` → `com.devkoan.ScheduleDensityApp`
      (project.yml `bundleIdPrefix: com.devkoan`·`PRODUCT_BUNDLE_IDENTIFIER`)
      - FeedbackHub `appIdentifier`는 기존 피드백 데이터 연속성 위해 `com.example...` 유지(의도적)
      - ⚠️ 번들 ID 변경 = 앱 스토어상 새 앱 취급. 프로비저닝 프로필 재발급 필요할 수 있음

## 할 일 뎁스(단계) — 2026-08-22, iOS·맥 동시 구현 (양쪽 빌드 성공)
할 일 하나를 100%로 놓고, 그 안을 '일이 되어야 하는 순서대로' 쪼갠다.
체크로 끝내는 게 아니라 **탭하면 다음 단계로 바뀐다**. 비중은 예상 시간 비율로 자동.

- [x] 공유 코어 `TodoTree.swift` — 순수 로직, iOS `Shared/`와 맥 `WeekBlocks/`에 **같은 파일로 복제**
      (부모-자식 색인 / 잎 순서 / 시간 합 / 비중 / 진행률 / advance·rewind / 조상 롤업)
      - 비중 = 예상 시간 비율. 중첩되면 조상 비중이 곱해진다 (50% 안의 60% → 30%)
      - 부모 완료 = 자식 전부 완료(자동 롤업), 부모 시간 = 자식 시간 합(자동 재계산)
      - 부모가 사라진 고아 단계는 최상위로 취급, 순환 참조는 깊이 12에서 멈춤
      - swiftc 단독 검증 통과 (비중·진행률·탭 전진·되돌리기·시간 변경·순환)
- [x] 모델: `BacklogItem.parentToken: String?` 추가 (부모의 dragToken). 양쪽 동일
- [x] iOS 할 일 탭: 목록은 최상위만, 한 줄에 '지금 할 단계 + 진행률 + n단계 중 m번째'
      - 체크 원 탭 = 지금 단계 끝내고 다음으로 / 완료된 줄 다시 탭 = 마지막 단계 되돌리기
      - 줄을 누르면 `TodoDetailView` — 단계 트리, 추가·이름/시간 수정·순서 이동·삭제
      - '오늘로 배정'은 제목은 최상위 그대로(배지·취소가 계속 맞아야 함), 시간만 현재 단계 기준
- [x] 위젯: 스냅샷에 `stepTitle`·`progress` 추가(옛 스냅샷 호환), 홈 위젯 2줄·잠금 인라인에 단계 표시
- [x] 맥 백로그: 카드에 지금 할 단계·진행률, 카드의 단계 버튼/컨텍스트 메뉴로 전진·되돌리기
      - `TodoStepsView` 시트에서 단계 추가·시간(스테퍼)·순서·삭제
      - 요일로 드래그: 단계가 있으면 **지금 단계만** 블록으로 올리고 항목은 백로그에 남긴다
        (단계가 없는 할 일은 종전대로 통째로 옮겨지고 백로그에서 사라진다)
      - 할 일 작성 시트·전체 백로그도 최상위만 나열, 이월·삭제는 단계까지 통째로


### 쪼개기 도우미 — 조각 시간 연구 반영 (2026-08-23)
사용자가 감으로 쪼개지 않도록 앱이 판정과 힌트를 준다. 공유 코어 `TodoSplitAdvisor.swift`
(iOS `Shared/` ↔ 맥 `WeekBlocks/`, 같은 파일 복제).

- [x] 단계 판정: 조각(≤15분) / 짧은 덩어리 / 덩어리(≥45분) + 제목 낱말 사전
      - 시동 비용 큰 낱말(쓰기·구현·설계·학습…)이 조각 시간에 들어가면 경고 (Mark 2008, 재개 23분)
      - 2시간 넘는 잎 단계는 "한 번에 안 끝남" 경고 (Leroy 2009, 주의 잔여물)
      - 결정 낱말(정하기·고민·검토)은 조각에서 안 닫힘 → 덩어리로 안내
      - 몸 낱말(운동·스트레칭·계단)은 조각 OK (Stamatakis 2022 VILPA)
      - 배수구 낱말(SNS·유튜브·피드)은 "일이 아니라 조각이 새는 곳"
- [x] 구성 조언: 조각 단계 없음 / 마감(닫기) 단계 없음 / 너무 큰 단계 /
      짧게 잡힌 덩어리 작업 다수 / 결정이 작업 뒤에 있음 / 잘 쪼갠 경우 칭찬
- [x] 쪼개기 도우미 뼈대 4단계 (결정→준비→작업→마감) 한 번에 생성 — 양쪽
- [x] 표시: 단계 행·입력 중 실시간 판정·수정 시트(iOS)·맥 시트와 백로그 카드에 조각/덩어리 태그
      할 일 목록(iOS)·백로그 카드(맥)의 '지금 할 단계'에도 태그 → 5분 생겼을 때 집을 것이 보인다
- [x] swiftc 단독 검증 (판정 10종·구성 조언 3종)
- [x] (아이디어) "지금 5분 있어요" 필터 — 아래 라벨 필터로 구현

### 시간을 위에서 아래로 + 라벨 (2026-08-23)
"상위 일이 몇 시간 걸리는지 예상치를 꼭 받고, 하위 일들이 그걸 나눠 가진다."
시간의 방향이 뒤집혔다 — 전에는 부모 시간 = 자식들 합(아래→위)이었다.

- [x] `TodoTree` 예산 계산 재작성 (양쪽 레포 동일 파일)
      - 부모의 예상 시간이 100%. 자식들의 합은 **언제나** 부모의 시간
      - 새 단계는 기본 N분의 1 (`giveInitialShare`), 첫 단계는 부모 전체를 물려받음
      - 한 단계를 직접 조정하면(`setHours`/`setWeight`) 나머지가 남은 몫을 다시 나눔 → 합계 100%
      - 직접 정한 단계는 `isManualWeight`로 잠기고 자동 재분배에서 빠짐 (`releaseManual`로 해제)
      - `setTotalHours` = 전체 시간 변경 시 아래 단계들이 비율 유지한 채 함께 조정
      - `splitEvenly`(N분의 1 리셋) / `fit`(삭제·동기화 어긋남 복구)
      - 분 단위 정수 계산 + 남는 분 앞에서부터 배분 → 60분을 7단계로 나눠도 합이 정확히 100%
      - `rollUp`은 완료 상태만 굴린다(시간은 더 이상 위로 안 올라감), `syncHours` 제거
      - swiftc 단독 검증 통과 (N분의 1·직접 조정·잠금 유지·전체 시간 변경·나머지 분·삭제·리셋·진행률)
- [x] 라벨 = 예상 시간 (`TodoLabel`: 지금 바로 15분 / 앉아서 한 번 30분 / 집중 한 판 1시간 /
      시간 잡고 2시간 / 반나절 4시간). 적을 때 **반드시 하나 고르게** 해서 예상치를 꼭 받는다
      - 모델: `BacklogItem.labelRaw`·`isManualWeight` 추가 (옵셔널/기본값 = 라이트웨이트 마이그레이션)
      - 라벨 없는 옛 항목은 예상 시간에서 가장 가까운 라벨로 짐작 (`TodoLabel.nearest`)
- [x] 화면을 '라벨 먼저'로 — 작은 조언 글이 너무 많아 바로 못 하던 문제
      - 목록·단계 행에 라벨 칩(아이콘+이름+시간), 단계 행에 비중 막대 + 큰 % 숫자
      - 긴 쪼개기 조언은 접어 두고(경고 개수만 표시), 행에는 경고 한 줄만
      - iOS 상세 헤더에서 전체 예상 시간을 바로 고침, 단계 섹션에 'N분의 1로' 버튼
      - 단계 추가 시 '자동 N분의 1' 또는 라벨을 골라 그만큼 떼어 주기
- [x] "지금 5분 있어요" 필터 — 목록 위 라벨 칩으로 걸러 보기 (지금 할 단계의 라벨 기준)


### 조언은 전부 TipKit으로 (2026-08-23)
화면에 조언을 상시로 깔면 정보가 많아 못 시작한다. 알려줘야 하는 건 전부 팁으로 뺐다.
공유 파일 `TodoTips.swift` (iOS `Shared/` ↔ 맥 `WeekBlocks/`, 같은 내용 복제, 두 pbxproj에 등록).

- [x] `TodoTips.configure()` — 앱 진입점(`ScheduleDensityApp.init` / `WeekBlocksApp.init`)에서 한 번
      (`displayFrequency: .immediate` — 어차피 팁마다 한 번 닫으면 끝)
- [x] 규칙 있는 팁 (`@Parameter`로 조건 저장, 조건 맞을 때만 등장)
      - `LabelPickTip` — 라벨을 한 번도 안 골라봤을 때 "라벨이 곧 예상 시간입니다"
      - `FragmentFilterTip` — 할 일 3개 이상 쌓이면 "지금 10분 났을 때" 라벨 필터 안내
      - `ShareSplitTip` — 단계가 둘 이상 생기면 N분의 1·합계 100% 규칙 설명
      - `LockedShareTip` — 비중을 처음 직접 정하면 자물쇠의 뜻 설명
- [x] 내용이 그때그때 다른 팁 (id를 종류별로 따로 둬서, 닫으면 **그 종류만** 안 뜬다)
      - `SplitHintTip` — 구성 조언(`SplitHint`) 중 가장 중요한 하나. `SplitHint.code` 신설이 팁 id
      - `StepWarningTip` — 단계 경고는 **지금 할 단계 하나**에만. 모든 줄에 깔지 않는다
- [x] 걷어낸 것: 상세 화면의 '쪼개기 조언' 섹션(DisclosureGroup)과 `HintRow`,
      단계 줄마다 붙던 경고·이유 문구, 입력 중 실시간 판정 문구
- [x] 팁이 이미 닫힌 자리에 빈 줄이 남지 않도록 `shouldDisplay`로 걸러서 그린다
- [x] 설정 > 조언 > '할 일 조언 다시 보기' (`Tips.resetDatastore`) — 양쪽 앱
- [x] 시뮬레이터 실행 확인: TipKit 데이터스토어 로드 OK, 실행 중 오류 없음

## 적는 자리를 목록 안으로 (2026-08-24) — iOS 빌드·시뮬레이터 확인

하단 입력 바에 적으면 '폼을 채워 제출하는' 느낌이라 목록에 한 줄 얹는 감이 안 났다.
미리 알림처럼 **목록 맨 아래 빈 줄**에 바로 적는 방식으로 바꿨다.

- [x] TodoView: `.safeAreaInset(.bottom)` 입력 바 제거 → '이번 주' 섹션 끝의 `newTodoRow`
      - 라벨 필수(추가 버튼 비활성) 해제. 라벨은 줄 안 칩 메뉴이고 지난 값이 따라온다(`@AppStorage`)
      - 필터가 걸려 있으면 새 줄도 그 라벨을 따라간다 (적은 게 필터에 걸려 사라지지 않게)
      - 엔터 = 한 줄 확정 + 빈 줄 유지 / 빈 줄에서 엔터 = 키보드 내림
      - 툴바 `+`는 빈 줄로 포커스, ScrollViewReader로 빈 줄을 계속 보이게 따라감
      - '할 일이 없습니다' 빈 화면 제거 — 빈 줄 자체가 적는 자리다(섹션 footer로 안내)
- [x] TodoDetailView: 같은 방식으로 단계 목록 끝에 `newStepRow`
      - 몫은 '자동 N분의 1' 기본 + 칩 메뉴로 라벨 선택. 하위 단계는 들여쓰기로 표시
      - '첫 단계 추가하기' 버튼 제거(빈 줄이 대신), 쪼개기 도우미는 빈 줄 아래로
- [x] 팁이 입력 줄 위로 끼어들며 포커스가 풀리던 문제 — TipView를 입력 섹션 밖으로 빼고
      추가 후 다음 런루프에 포커스 재확보. `.scrollDismissesKeyboard(.interactively)`
- [x] LabelPickTip은 적기 시작한 뒤에만 (앱 켜자마자 뜨던 것 수정)

- [x] 빈 줄 안내말 '다음 단계' → '세부 단계'
- [x] 세부 단계 줄에 비중 슬라이더 (정적 막대를 대체)
      - 부모 안에서 차지할 몫을 5~100%(5단위)로 직접 끈다. 손을 뗀 순간에만 반영 —
        매 틱마다 저장하면 형제가 계속 다시 계산돼 손잡이가 튄다
      - `tree.setWeight` → 나머지 단계가 남은 몫을 다시 나눠 합계는 언제나 100%
      - 형제가 있을 때만 나온다 (혼자면 언제나 100%라 만질 게 없다)
      - 직접 정하면 자물쇠가 붙고, **자물쇠를 누르면** 자동 N분의 1로 돌아간다
        (팁이 이미 그렇게 말하고 있었는데 실제로는 눌리지 않았다)
      - 끄는 동안만 % 숫자가 뜨고, 값이 반영되면 지운다 — `onEditingChanged`의
        끝을 못 받는 경우가 있어 `onChange(of: shareInParent)`로 확실히 턴다

## 무지개에서 고정 루틴 빼기 (2026-08-24)
- [x] `WeekBlocksStore.loadVisualEvents`에서 **루틴을 종류 불문 전부 제외**(계획 블록만 그린다).
      처음엔 `kind == .fixed`만 뺐는데 '식사'가 그대로 보였다 — 쿼터 루틴은 시각이 유연해서
      7일 평균 부하 밴드로 **모든 요일에** 깔리기 때문. 고정이든 쿼터든 매일 바닥에 깔려
      이번 주에 정한 일의 밀도를 덮는다. 맥 타임라인에는 그대로 남는다.
      어댑터의 루틴 변환 코드는 그대로 두고 입력만 비웠다(되살리기 쉽게). 설정 토글 설명에도 명시.

## 무지개를 종료일까지 이어 칠하기 (2026-08-24) — 시뮬레이터 확인

주 1회 연습이라도 두 달 뒤 공연이면 그 두 달은 이 일에 매여 있는 시간이다.
연습하는 날만 칠하면 무지개에서 그 두 달이 비어 보여, 실제로 짊어진 무게가 안 보였다.

- [x] `Event.spansOn(date:)` — 시작일~종료일(무한 반복이면 +365일) 안인지.
      요일·35일 패턴은 보지 않는다. 단 '이 날짜만 제외'로 손수 뺀 날은 뺀다.
- [x] `DayDensity.spanEvents` — 하는 날은 아니지만 기간 안인 이벤트들(시작일 순 고정).
      **`density`에는 넣지 않는다** — 그날 실제로 손을 쓰는 양이 아니라서,
      넣으면 자유시간 분석·추천·통계가 통째로 부풀어 버린다.
- [x] `DateRow.getEventForLane` → `(event, isOccurring)`.
      **하는 날이 우선** — 한 레인을 여러 일정이 번갈아 쓰는(gap filling) 경우
      진한 칸이 옅은 칸에 밀리면 안 된다.
- [x] `SpanFillBlock` — opacity 0.20, 기간 첫날·마지막날만 모서리를 둥글게.
      실제로 하는 날(`EventLaneBlock`, 0.65~1.0)이 먼저 읽히도록 충분히 옅게.
- [x] 설정 > '종료일까지 이어서 표시' (기본 켜짐, `fillSpanToEndDate`)
- 확인: 주 1회(수) · 2달짜리 일정 → 8/24~10/23이 옅게 이어지고 매주 수요일만 진하게,
  10/24부터는 빈칸. 매일 하는 일정(selectedWeekdays == nil)은 달라지는 게 없다.

## ⚠️ 두 레포 공유 모델 드리프트 (2026-08-22 확인)
맥에 `전파 계약`(287f17f)이 들어가면서 공유 모델이 갈라졌다. iOS는 아직 못 따라감:
- `BacklogItem` — 맥에만 전파 필드 13개 (needsBroadcast/deadline/latestDate/…)
- `PlanBlock` / `BacklogCategory` / `Routine` — 맥이 더 많음
- iOS에 없는 필드라 아이폰에서는 전파 항목이 그냥 일반 할 일로 보인다 (데이터는 안 깨짐)

## 정리 필요

## iOS 시각화 연동 (WeekBlocks 데이터 → 욕망의 무지개 밀도 뷰)
방향 확정: **같은 iCloud 계정(private DB)** 전제, iOS는 **읽기 전용 소비자**.
WeekBlocks `Routine`/`PlanBlock`을 메모리상 `Event`로 변환해 기존 밀도 파이프라인 재사용.

- [x] 3a. 어댑터 순수 코어: `WeekBlocksAdapter`(타깃 의존성 없음) — `WBRoutineInput`/`WBBlockInput` → `WBVisualEvent`
      - PlanBlock → 해당 주 단일일(weekStart+요일, hoursPerDay=durationHours)
      - Routine.fixed → 주간 반복(selectedWeekdays, hoursPerDay=durationHours)
      - Routine.quota → 7일 평균 부하 밴드(hoursPerDay=weeklyHours/7)
      - 요일 변환 mon0→iOS weekday, 날짜·색·필터 모두 swiftc로 단위 검증 통과 ✅
- [x] 1·2. 모델 공유·store: Models/Routine/PlanBlock을 iOS 타깃에 포함, Routine 색상헬퍼는 Theme(macOS)로 분리.
      `WeekBlocksStore`(Services) = 별도 읽기전용 CloudKit 컨테이너(`iCloud.com.devkoan.ScheduleDensity`), Event 스토어와 분리.
      entitlements 컨테이너 추가 + Background Modes(Remote notifications). pbxproj에 어댑터/스토어 정식 포함.
- [x] 3b. 배선: WeekBlocksStore.loadVisualEvents()가 Routine/PlanBlock→어댑터→[Event](insert 금지).
- [x] 4. 표시: ScheduleViewModel.fetchEvents()에 합쳐 투입(전 화면 반영) + SettingsView "무지개 공방 계획 표시" 토글(기본 ON).

## macOS(WeekBlocks) 피드백 반영 (2026-06-23) — macOS 빌드 성공
- [x] 1. 타임라인 격자 6h → 3h 세분화 (DayTimelineRow 격자 major 3h, HourAxis 0·3·6…24)
- [x] 2. 짧은 블록 텍스트 — 임계값 30→18 + minimumScaleFactor + 툴팁에 계획 이름 노출
- [x] 3. 유연 쿼터 대비 강화 — 고정 위에 겹칠 때 흰 테두리 링 + 채움 0.20→0.32
- [x] 4. '구체성 체크' 버튼 제거 — 편집기 진입 시 항상 실시간 피드백
- [x] 5. 계획 블록을 다른 요일로 드래그 이동 (BlockChip draggable + 드롭에서 day 변경)
- [x] 6. '이번 주 계획' 순서 = '요일별 하루' 타임라인 순서 일치
      - DayPlanItem을 occurrence 기반으로(고정/끼니세션/블록) 재정의, TimelineLayout.segments의 seg.start로 정렬
      - 자정 넘긴 고정 루틴(수면)은 조각마다 따로 → 위·아래 두 번 표시
      - 유연 쿼터(끼니)는 다른 일정과 안 겹치는 세션만 자기 시각에 표시(겹치면 접음), 부제에 세션 시각

## WeekBlocks 기능 백로그 (흡수)

## 공유 세그먼트 감추기 (2026-08-24)
- [x] 할 일 화면: 공유 중도 아니고 받은 공유 항목도 없으면 '내 할 일 / 공유' 세그먼트를 통째로 감춤
      (TodoView.showsFamilyTab / visibleTab, 공유가 끊기면 선택도 '내 할 일'로 복귀)

## 조각 시간 연구 재점검 — 앱이 연구와 어긋나던 곳 고치기 (2026-08-25) — iOS 빌드·시뮬레이터 확인

판정 로직(TodoSplitAdvisor·TodoLabel)은 연구를 잘 옮겨 놨는데, 그 위에 얹힌 **집계와 추천**이
반대 방향으로 가고 있었다. 여섯 군데를 고쳤다.

### 1. 합계를 내지 않는다 (조각 ≠ 덩어리)
`TodoView` 헤더가 `items.reduce { totalHours }`로 **조각과 덩어리를 더해** 한 숫자로 보여줬다.
'바로 15분' 넷 + '몰입해서 1시간' = "2시간". 그 2시간은 어느 쪽으로도 쓸 수 없는 숫자다.
- [x] `TodoTree.tally(of:)` / `currentTally(of:)` + `LabelTally` 신설 — 착수 조건별로 갈라 세고
      **하나로 접지 않는다.** 정렬은 언제나 `TodoLabel` 선언 순서(항목이 줄어도 칩이 자리를 안 바꾸게).
- [x] 목록 헤더 = 개수만. 시간은 조건별 칩이 말한다. 상세 헤더의 "다 하면 N시간"도 '남은 몫' 칩으로 교체
- [x] `TodoLabelChip`에 `count` 추가 (개수·시간이 **한 조건 안에서만** 짝이 맞으므로 칩 안에 함께 둔다)

### 2. "지금 5분 있어요" 필터 복구
8/24 '적는 자리를 목록 안으로' 개편 때 필터 UI가 통째로 사라졌었다. `FragmentFilterTip`은
살아 있는데 `itemCount`를 세팅하는 데가 없어 **영영 안 뜨는 팁**이었고, 떴어도 없는 기능을 안내했다.
if-then 계획의 '만약' 쪽이 빠진 상태였다 (Gollwitzer & Sheeran 2006, d = .65).
- [x] 목록 위 칩 줄 = 갈라 센 셈이자 곧 필터. **셈과 필터가 같은 칩인 것이 요점** —
      "바로 2"를 보고 누르면 정확히 그 2줄이 남는다 (`currentTally` ↔ `facingStep` 기준을 맞췄다)
- [x] 셈은 언제나 필터 **이전** 집합으로 낸다 (걸러진 것으로 세면 다른 칩이 0이 되어 못 돌아온다)
- [x] 필터가 걸려 있으면 칩 줄을 반드시 남긴다 — 마지막 한 줄을 끝낸 순간 줄이 사라지면
      필터를 풀 길이 없어 목록이 빈 채로 잠긴다
- [x] 빈 줄의 조건도 필터를 따라가고, 다른 조건을 골라 적으면 필터를 푼다(방금 적은 게 안 사라지게)
- [x] `refreshTipRules`에서 `FragmentFilterTip.itemCount` 세팅

### 3. 라벨을 고르게 해놓고 낱말로 다시 판정하던 것
`hints(rootTitle:steps:)`가 `label`을 안 받아서, 사용자가 '바로'라고 골라 둔 단계를 앞에 두고도
제목에 조각 낱말이 없으면 "5분에 집을 단계가 없습니다"라고 했다.
- [x] `steps`에 `label` 추가. 조각/덩어리 판정과 '결정이 작업 뒤에 있다'는 **라벨이 정한다**
- [x] 낱말 사전은 **경고에만** 남긴다 (제목과 시간이 어긋나는 경우 — "원고 쓰기"에 15분)
- [x] 라벨을 안 고른 옛 항목은 낱말 폴백이 그대로 받아준다
- [x] swiftc 단독 검증 10종 통과 (라벨 우선·기다림은 조각 아님·decision-late·폴백·경고 유지)

### 4. 점유율 분모가 24시간이던 것 + 추천기의 상한
`getWeekInsights`는 `totalHours / 24.0`, 같은 파일 `analyzeFreeTime`은 `24 - sleep`.
**두 군데가 다른 분모**를 썼고, 6시간 잡힌 하루가 25% → "한가해요"로 읽혔다.
- [x] `LoadLevel` 신설 — 기준은 '꽉 찼나'가 아니라 **'80% 선을 넘었나'** (DeMarco, *Slack*:
      80→90%에서 대기 시간 2배, 100%에서 사실상 무한대). easy/normal/tight/over
- [x] `DayInsight.capacityHours` = 24 − 잘 시간. 점유율은 1.0을 넘을 수 있게 두고 막대만 자른다
- [x] 인사이트 카드 색·문구를 `LoadLevel`로 통일 (0.3/0.6 하드코딩 제거, 4장 × 2파일)
- [x] '가장 한가한 날' → '여유가 가장 많은 날' + 잡힌 시간 대신 **남은 여유**를 적는다
- [x] `recommendScheduleSlots`: `slotScore += avgAvailableHours * 5.0` 제거.
      그건 "가장 한가한 날에 넣으세요"라는 뜻이고 상한이 없어 가동률을 100%로 민다
      (시간 사용 리바운드 효과). 지금은 **넣고 난 뒤의 가동률**을 보고 80% 위로는 가파르게 감점
- [x] `FreeTimeSlot.projectedUtilization` 추가 → `AddEventView`가 "넣으면 72%"를 색과 함께 표시
- [x] 점수 복제본으로 수치 확인: 85%짜리 날이 63.5점 → 4.5점으로 밀려남, 103%는 −139.9점

### 5·6. 회복 칸과 회수 장부 — `WeekLedger` + `WeekLedgerView` (할 일 툴바 왼쪽)
앱에 일·계획·루틴만 있어서, 휴식은 **아무것도 안 한 시간**으로만 보였다.
- [x] `Shared/WeekLedger.swift` — 주 단위 장부. **회수는 조각/블록 두 칸으로 끝까지 따로 센다**
      (합치면 "50분 벌었는데 왜 아무것도 못 했지"가 된다). 회복은 횟수·분을 성과와 분리해 적는다
- [x] `Views/WeekLedgerView.swift` — 남은 몫(갈라 센 것) · 회수 · 회복 세 칸.
      회복 footer에 Albulescu 2022 수치를 그대로 적었다 (활력 d=.36 · 피로 d=.35 ·
      **성과는 유의하지 않음** d=.16, p=.116) — 성과를 기대하니까 헛되게 느껴지는 것이라서
- [x] 저장은 App Group UserDefaults. **CloudKit 스키마를 안 건드린다** → 배포 전 deploy 불필요,
      맥앱·기존 데이터와 무관. 대신 기기 간에 따라다니지 않는다

## 단계 순서(순서대로 / 아무거나) — 2026-08-31, iOS 빌드 성공

지금까지 앱은 **모든 쪼개기를 사슬로 봤다.** `currentStep`이 '첫 번째 미완료 잎'이라
'초고 → 퇴고 → 발행'이든 '업체 예약 / 주소 이전 / 짐 싸기'든 똑같이 줄을 세웠다.
뒤의 것은 셋 다 지금 할 수 있는데 하나만 보여주니, 5분이 났을 때 집을 게 화면에 없었다.

**단계마다 걸지 않고 묶음마다 건다.** 사람이 손으로 쪼갠 네댓 줄에서 일부만 순서가 있는
경우는 드물다 — 대개 통째로 사슬이거나 통째로 자루다. 단계마다 의존성을 걸면 그건
그래프이고 화살표와 관리 부담이 따라온다. 1비트로 끝나는 것을 그렇게 살 이유가 없다.

- [x] `Shared/BacklogItem+StepOrder.swift` — `StepOrder{sequential, free}`.
      저장은 **묶음의 `labelRaw`에 `order:` 접두어** (`pick:`을 그렇게 넣었던 것과 같은 수).
      `pick:`은 잎에만, `order:`는 묶음에만 쓰여 겹치지 않는다 — 묶음의 조각 판정은
      앱이 아예 안 읽는다. **CloudKit 스키마 변경 없음 → 배포 전 deploy 불필요**
- [x] `TodoTree.currentStep` 재작성: 층마다 제 스위치를 본다.
      `.sequential`은 첫 번째(예전과 동일), `.free`는 **조각인 것 먼저**.
      순서를 걷어내고 나서야 두 질문의 판정이 '다음에 뭘 세울까'에 실제로 쓰인다.
      묶음이 섞여도 각 층이 제 스위치를 따른다
- [x] 데이터가 어긋났을 때(동기화 중 묶음만 완료 표시) 잎을 직접 훑는 대비책.
      없으면 그 할 일이 목록에서 '다 끝난 것'처럼 사라진다
- [x] `lastDoneStep`: `.free`에서는 목록 마지막이 아니라 **`completedAt`이 가장 늦은 것**을 되돌린다
- [x] `currentStepNumber`는 `.free`에서 nil. 세는 말은 `stepProgressPhrase`가
      "3단계 중 2번째" / "3개 중 1개 끝"으로 나눠 낸다 (VoiceOver 문구도 여기로)
- [x] `TodoDetailView`: 단계 섹션 헤더 오른쪽 메뉴(직계 자식이 둘 이상일 때만),
      하위 묶음은 줄 컨텍스트 메뉴에서. `.free`면 ▶︎ 화살표·주황 배경을 안 단다
      (기다릴 차례가 없는데 차례처럼 보이면 그게 거짓말이다). 헤더 칩은 '지금 집을 것'
- [x] `StepEditSheet`에 묶음 분기: 시간·조각 판정을 감춘다.
      **묶음의 `labelRaw`를 판정이 덮어쓰면 순서가 지워지기 때문이다.**
      같은 이유로 `TodoView.setMarked`도 묶음에 직접 쓰지 않게 막았다(단계가 다 끝난 경우)

## 부분 유료 — '모두 열기' 평생 1회 구매 (2026-08-31, iOS 빌드 성공)

**유료로 가른 것은 곁다리뿐이다.** 무지개·할 일 쪼개기·두 질문·단계 순서는 전부 무료다.
값을 받겠다고 핵심을 잠그면 앱이 무엇인지가 흐려진다.

잠그는 다섯: 홈·잠금 화면 위젯 / 캘린더에서 가져오기 / 일정 공유 / 일정 통계 / 회수 장부.

- [x] `Shared/ProEntitlement.swift` — `ProFeature` 목록 + App Group에 구운 열림 한 줄.
      **위젯 익스텐션은 결제를 조회할 수 없으므로** 앱이 적고 위젯은 읽기만 한다
      (스냅샷을 넘기는 방식과 같다). 위젯 타깃 sources에 이 파일만 추가
- [x] `Services/PurchaseManager.swift` — StoreKit 2, 비소모성 하나.
      권한의 근거는 언제나 `Transaction.currentEntitlements`이고, App Group의 한 줄은
      위젯용 거울이라 앱이 켜질 때·활성화될 때마다 덮어쓴다. `Transaction.updates` 구독,
      `AppStore.sync()` 복원(심사 요구), pending(가족 공유 승인 대기)은 실패로 안 적는다
- [x] `Views/PaywallView.swift` — **무엇이 무료인지 먼저 말한다.** 잠긴 것부터 늘어놓으면
      안 사는 사람이 앱을 못 쓴다고 오해하고 지운다. 값·버튼은 하단 고정,
      상품을 못 받아오면 값을 지어내지 않고 버튼을 막는다
- [x] 게이트: 설정(통계·캘린더 가져오기·공유 탭 토글) / 할 일 툴바(회수 장부) /
      앱 루트(공유 탭 자체 — 설정 스위치만 막으면 전에 켜 둔 사람이 그냥 통과한다) /
      위젯 둘(잠금 화면 인라인·원형은 자리가 좁아 문구를 따로)
- [x] 위젯 갤러리 미리보기(`context.isPreview`)에서는 잠그지 않는다 — 뭘 얻는지 보여줘야
      살지 말지를 정한다
- [x] `Products.storekit` + 스킴 `storeKitConfiguration` (시뮬레이터 결제 시험용)
- [x] **기존 사용자 유예.** 이 다섯은 1.0.9까지 무료로 배포돼 있었다. 업데이트 한 번으로
      쓰던 기능이 잠기면 값을 받는 게 아니라 뺏는 것이다. 이 버전 첫 실행 때 이미 적어 둔
      일정·할 일이 있으면 영구히 열어 둔다 (`ProEntitlement.grandfathersExistingUsers`)

### 남은 것
- [x] **App Store Connect에 상품 등록 필요** — 비소모성 `com.example.ScheduleDensityApp.pro`,
      이름 '모두 열기'. 등록 전에는 페이월 버튼이 '값을 불러오는 중…'으로 막혀 있다 → 등록 · 승인됨 (위 1.1.8 절)

## 번개 위젯 — 지금 집을 수 있는 조각만 (2026-08-31, iOS 빌드 성공)

'할 일' 위젯은 **최상위 할 일 하나에 한 줄**이고 그 안의 '지금 할 단계'를 접어 넣는다.
그런데 5분이 났을 때 필요한 건 '무슨 일이 남았나'가 아니라 **'지금 집을 게 뭐가 있나'** 다.
목록의 단위가 달라서 기존 위젯을 고쳐 쓸 수 없었다 — 그래서 위젯을 따로 냈다.

- [x] `TodoTree.availableSteps(of:)` — **지금 손댈 수 있는 단계 전부.**
      표시해 둔 단계(`isMarkedNow`)가 먼저, `.sequential` 묶음은 첫 번째 하나,
      `.free` 묶음은 남은 것 전부. **순서 스위치가 여기서 값을 한다** —
      순서 없는 묶음은 남은 조각이 전부 지금 집을 수 있는 것이다
- [x] `TodoWidgetSnapshot.Fragment` + `fragments`/`fragmentCount`.
      **같은 스냅샷 파일에 얹었다** — 통로를 하나로 두면 갱신 지점도 하나다
- [x] ⚠️ `TodoWidgetSnapshot`에 명시적 `init(from:)` 추가.
      새 키가 없는 옛 파일에서 디코딩이 실패하면 `read()`가 `.empty`를 돌려주는데,
      그러면 앱을 한 번 열기 전까지 **할 일 위젯까지 같이 빈다**.
      `swiftc`로 옛/더옛 JSON 두 벌 디코딩 + 새 스냅샷 왕복을 직접 확인했다
- [x] `TodoWidgetSync.makeFragments` — 위젯은 판정을 안 한다(사전을 안 들고 있다).
      앱이 `availableSteps` × `TodoSplitAdvisor.advice(...).isFragment`로 걸러 굽는다.
      **사람이 표시한 것이 앱의 짐작보다 앞선다**(안정 정렬)
- [x] `TodoWidget/FragmentWidget.swift` — 홈(소·중·대) + **잠금 화면(가로형·인라인·원형)**.
      원형도 넣었다. '할 일' 위젯에서는 원 안에 개수밖에 못 넣어서 뺐지만,
      여기서는 **개수가 곧 전언**이다("지금 집을 게 몇 개 있나")
- [x] 채운 번개 = 사람이 표시한 것, 빈 번개 = 앱 판정. 색은 `TodoView.nowGreen`과 같은 값 —
      두 화면에서 같은 것을 가리키므로
- [x] 빈 상태를 빈 화면으로 두지 않는다 — "지금 집을 조각이 없어요" + 어떻게 채우는지 한 줄
- [x] `ProEntitlement` 게이트 + 갤러리 미리보기는 안 잠금 (다른 위젯과 같은 규칙)
- [x] 딥링크 호스트 `rainbow://fragment` 를 따로 뒀다. 지금은 '할 일' 탭에 내리지만,
      조각만 보는 자리가 생기면 위젯을 안 고치고 앱에서만 갈아끼운다

## 단계를 끌어서 옮기기 (2026-08-31, iOS 빌드 성공)

- [x] `stepsSection`의 `ForEach`에 `.onMove(perform: moveRows)`.
      적는 빈 줄은 `.moveDisabled(true)` — 언제나 단계들 맨 아래여야 한다
- [x] ⚠️ **줄의 `.contextMenu`를 걷어냈다.** 롱 프레스를 컨텍스트 메뉴가 가져가면
      끌어서 옮길 수가 없다. 메뉴에 있던 것은 전부 다른 데 있다 —
      하위 단계·이름·삭제는 스와이프, 묶음의 단계 순서는 편집 시트, 위로/아래로는 드래그
- [x] `moveRows` — **형제끼리만 옮긴다.** 목록은 트리를 평평하게 편 것이라 놓은 자리
      하나로는 '그 줄 다음'인지 '그 줄 안으로'인지를 못 가린다. 가로 위치까지 보면
      손이 조금만 흔들려도 남의 묶음 안으로 들어간다. 놓은 자리는 **가장 가까운 형제 경계**로.
      묶음을 끌면 하위도 같이 간다(`parentToken`은 안 건드리고 `sortIndex`만 다시 매김)
- [x] 자기 하위 단계 위에 놓으면 no-op (하위는 형제가 아니라 안 세어져 `to == from + 1`)
- [x] **드래그는 눈으로 하는 일이라 VoiceOver로는 안 잡힌다** → 줄에
      `.accessibilityAction(named:)` 으로 위로/아래로를 남겼다 (로터의 '동작')
- [x] 편집 시트에 '자리' 섹션 — 위로/아래로 + "3개 중 2번째". 끌기가 안 되는 상황
      (스위치 컨트롤 등)과 손이 미끄러지는 경우의 길. 양 끝에서는 그 방향 버튼을 막는다
- [x] 단계 섹션 footer에 "길게 눌러 끌면 순서가 바뀝니다" 한 줄

손으로 검증한 자리 매핑 (root 아래 A, B[B1,B2], C → 평평한 목록 5줄):
맨 뒤로 / 맨 앞으로 / 남의 묶음 한가운데(→ 그 묶음 뒤) / 제 하위 위(→ no-op) /
하위끼리 맞바꾸기 / 하위를 목록 맨 위로(→ 제 묶음 안에서만) — 6가지 전부 의도대로.

## 분류를 만들고 고치는 자리 (2026-08-31, iOS 빌드·시뮬레이터 확인)

분류는 **고를 수는 있는데 만들 데가 없었다** — 처음 쓰는 사람에게는 고를 것이 하나도 없는
메뉴만 열렸다.

- [x] `Views/CategoryManagerView.swift` — 목록·만들기·고치기·삭제·순서(드래그).
      이름 옆에 **그 분류를 쓰는 할 일 수**를 적는다(지울지 말지를 거기서 판단한다)
- [x] 색은 `Rainbow.spectrum` 7색 그대로, 기호는 `categoryIconOptions` 16개.
      이름칸 왼쪽에 **고른 색·기호가 합쳐진 모습**을 미리 보여준다
- [x] ⚠️ 지울 때 그 분류를 쓰던 할 일의 `categoryID`를 **같이 끊는다.**
      안 끊으면 어디에도 없는 uuid가 남아, 나중에 같은 uuid가 생기면 되살아난다.
      지우기 전에 몇 개가 미분류로 바뀌는지 먼저 말해준다
- [x] 진입 둘: **할 일 상세의 '분류' 메뉴 맨 아래**(정하려다 '없네'를 알게 되는 자리)와
      **설정 > 할 일**
- [x] ⚠️ 설정은 **일정 스토어**에서 도는데 분류는 할 일 스토어에 있다.
      시트에 `TodoEventBridge.shared.todoContainer`를 붙여야 목록이 보인다

## 적자마자 번개가 뜨던 것 + 목록 아래 셈 (2026-08-31, 시뮬레이터 확인)

- [x] `TodoSplitAdvisor`: `durationHours <= 0`이 질문 둘에 **'예'**를 주고 있었다.
      낱말도 안 걸리면 질문 하나도 기본 '예'라, **새로 적은 줄이 전부 조각(⚡︎)**이 됐다 —
      아무 근거 없이 "이건 5분에 집을 수 있다"고 단언한 셈이다.
      '모른다'로 바꿨다. 조각은 낱말(전화·주문·예약·챙기기…)이나 적어 둔 시간이 만든다.
      ⚠️ 두 레포 공유 파일 — 맥에도 같이 옮길 것
- [x] 목록 아래 셈줄을 **기호+숫자**로 (⚡︎2 ◌3 🕐5 ✓1). 말 세 줄이 다 같은 회색이라
      정작 세려던 숫자가 글 속에 묻혀 있었다
- [x] 색·스와이프 설명 두 줄은 `ListLegendTip`(TipKit)으로. 한 번 뜨고 닫으면 안 뜬다
- [x] 셈이 빠진 빈 화면에는 다음에 뭘 하면 되는지 한 줄

---

## 언젠가 (지금은 안 봐도 됨)

하기로 정하면 맨 위 '지금 할 것'으로 올린다.

### 1. 정할 것
- [ ] 맥 레포 `unify/rainbow-record` 를 main 에 합칠지, 옛 앱 · 새 앱을 어느 브랜치로 낼지 (11-17)
- [ ] 이름 하나로: 스토어 '욕망의 무지개' · 맥 기기 표시 '무지개 공방' · 심사 답장 'Rainbow Craft' (11-17)
- [ ] 아이폰 할 일 목록을 프로젝트별로 어떻게 묶을지 — (a) 성질 칸 안에서 모으기 (b) 맨 위 칩으로 거르기 (c) 프로젝트 머리글 아래 성질 칸 (09-21)
- [ ] 위젯 · 공유 익스텐션에 프로젝트를 보여 줄지 (09-21)
- [ ] 아이폰도 `PlanBlock.iconName` 을 그릴지 (09-22)
- [ ] 맥 TaskTimer 를 아이폰 규칙(일정 끝까지 · 멈춤 없음 · 지난 만큼 흐른 채 · 겹친 일정 갈아타기)에 맞출지 (09-29 · 09-30)
- [ ] 종일 일정: 여러 날 종일을 아이폰도 늘여 그릴지 · 배경 종일을 무지개에서 뺄지 · 캘린더 종일을 하루 화면에 세울지 (10-01 · 09-28)
- [ ] 캘린더 '가져오기'와 '연동'을 같이 켜면 두 번 보인다 — 가져오기를 걷어낼지 (09-28)
- [ ] 주간 인사이트 '총 시간'이 겹친 회의 · 계획을 두 번 센다 — 고칠지 (09-28)
- [ ] 루틴 안에 얹힌 계획을 타이머 고르기 목록에 넣을지 — 사용자 답 대기 (09-29)
- [ ] 앱을 이틀 넘게 안 열면 타이머 위젯이 '지금 일정 없음' — 조각을 더 길게 실을지 (09-29)
- [ ] 설정 안내 '하루 화면에서 일정을 눌러 타이머를…' 문구 — 이제 한 번 더 눌러야 함 (10-12)
- [ ] 캘린더의 무지개 색처럼 하루 일정에도 색 표시 — 어느 화면인지 확인 (09-29)
- [ ] 아이폰에 맥의 전파 계약 모델 · 화면을 낼지 (08-22)
- [ ] 단위 시험 숙주 실행도 메모리 스토어로 돌릴지 (12-10)
- [ ] 처리방침 · 소개 페이지(docs/)에 결제 문구를 넣을지 (08-31)

### 2. 코드로 할 것
- [ ] 아이폰 프로젝트 관리 화면 — 이름 · 색 · 끝냄 · 삭제(할 일은 안 지움). 맥 `ProjectManagerView` 와 같은 규칙 (09-21)
- [ ] 맥 `RainbowEvent.spans/occurs/excludedDates` · `RainbowLane.load` 도 '가장 가까운 0시'로 읽기 (10-12)
- [ ] 옛 맥앱 종료 안내에 '백업 금고로 내보내고 새 앱에서 되살리기' (11-17)
- [ ] 맥에도 밀어서 지우면 죽는 꼴이 있는지 보기 (12-04)
- [ ] 동기화 상태 빈 화면: iCloud 미로그인 · 첫 내려받기 지연 · 오프라인 (iOS 연동 절)
- [ ] 가족 할 일(FamilyTodo)은 아직 단계 없이 1뎁스 (08-22)
- [ ] LeeoKit ru 71개 · id 8개 번역 빠짐 (09-26)
- [ ] 맥 '무지개 공방'도 외국어 기기에서 한국어가 뜨는지 (Reddit 제보, 09-26)
- [ ] 안 쓰는 문자열 "아직 안 보내고 있습니다. 켜셔야 나갑니다." 카탈로그에서 정리 (09-27)

### 3. 실기기 · 시뮬레이터로 눌러 볼 것
한 번에 몰아서. 맥 · 아이폰 두 대가 필요한 것은 ★
- [ ] 할 일: 밀어서 지우기 · 가운데 단계 고치기 (12-04) · 단계 끌어서 옮기기 (08-31) · 순서대로/아무거나 전환 (08-31) · 결산 칩과 '넣으면 N%' (08-25) · 팁이 뜨는 모습 (08-23)
- [ ] 처음 온 사람 튜토리얼 (11-03) · 추천 날짜 (12-01) · 맥 앱 안내와 배지 (09-26) · 피드백 화면 둘러보기 (09-26)
- [ ] 타이머: 제어센터 컨트롤 · 15분 전 예약 (10-28) · 앱 밖에서 아일랜드 · 스위치 끄고 켜기 · 고리 절반 (09-29) · 겹친 일정 알약 (09-30) · 타이머 위젯 숫자 흐름 (09-29)
- [ ] 하루 화면: 일정 눌러 상세 · 좁은 알약 제목 (10-12) · 맥 종일 줄과 아이콘 (10-01)
- [ ] 무지개: 격주 일정 (10-13) · 취소한 회의 날 칸 수 (10-13) · 기간 없는 할 일 묶음 줄 (09-28) · 루틴 안 계획 (09-28) · 고정 루틴 빠짐 (08-24) · 캘린더 연동 (09-28)
- [ ] 결제: 시뮬레이터 구매 · 복원 (08-31) · 아이패드 샌드박스 연간 · 평생 끝까지 (09-29) · 번개 위젯 · 잠금 화면 (08-31)
- [ ] 듀오: Xcode 27.1 로 빌드해야 펼친 배치가 켜짐 · 가로로 편 화면 · 반쯤 접기 (10-17)
- [ ] ★ 맥 ↔ 아이폰: 합집합으로 보이는지 · 업데이트 직후 두 벌 안 생기는지 · 단계 · 라벨 · 프로젝트 동기화 (10-12 · 08-22 · 08-23 · 09-21)
- [ ] ★ 옛 아이폰 앱이 할 일을 고쳐 올릴 때 맥이 붙인 projectID 가 남는지 (09-21)

### 4. 나중에 (아이디어 · 선택)
- [ ] 라이브 액티비티를 잠금 화면만 남기기 — 요청이 오면 (09-29)
- [ ] 내가 먼저 할 일 공유를 시작하는 진입점 (08-24)
- [ ] 회복 · 회수를 결산 밖에서 바로 적는 자리 (08-25) · `rainbow://fragment` 전용 화면 (08-31) · 단계를 다른 묶음으로 옮기기 (08-31)
- [ ] 하루 화면에 요일 줄로 날 넘기기 · 겹침 배지 · 아침/저녁 안내 (10-01)
- [ ] 쿼터 루틴을 '하루 흐름'으로 (TimelineLayout 공유 코어) · successCriteria 등 노출 (iOS 연동 절)
- [ ] ConcretenessChecker Level 2 · 3 · 시간 그리드 · 블록 드래그 · 반복 계획 블록 · 알림 · 메뉴바 위젯 (WeekBlocks 백로그)
- [ ] WeekBlocks 타깃 · 스킴 이름을 ScheduleDensity 계열로 (Xcode rename)

### 5. 알고만 둘 것
- 아이폰 앱을 맥에 깔아 쓰던 사람은 같은 보관함에 아이폰 형식 파일이 남아 맥 앱이 열다 실패할 수 있다 (11-17)
- 할 일 화면의 번개 줄(MarkedRow)은 밀어서 지울 수 없다 — 원래 그랬다 (12-04)
- 맥에만 있는 `ProMark` 스키마 · `PlanBlock.nextAction` (09-21)
- 12-10 에 통째로 두 벌을 올린 기기는 못 찾았다 (옛 11-23 주차 사본)

### 6. 이미 끝났을 것 같은 것 — 확인하고 지우기
지금은 2026.50.2(빌드 49)까지 나갔다. 아래는 그보다 옛 버전 이야기라 끝났을 가능성이 크다.
- [ ] 밀어서 지우기 수정(`f3ba940`)이 빌드 49 에 실렸는지 (12-10)
- [ ] 1.2.3 핫픽스를 먼저 낼지 정하기 (12-01)
- [ ] 1.1.6 · 1.1.7 · 1.1.8 제출 · 해결 센터 답장 · 유료 앱 계약 · 상품 '제출 준비 완료' · 구독 그룹과 `.pro` 재활용 (09-28 ~ 09-30)
- [ ] dev → main 병합 (처리방침 페이지) (09-28)
- [ ] iOS 연동 1 · 2단계(공유 모델 · 읽기 스토어) — 지금 코드에 다 있다
- [ ] 일정(Event)을 공유 스토어로 옮기기 · 금고 JSON 에 일정 — RainbowEvent 로 된 것 같다 (10-12)
- [ ] 두 레포 동시 수정 · 맥에 StepOrder 옮기기 — 레포가 하나로 합쳐졌다 (08-25 · 08-31)
- [ ] 옛 독립 폴더 `~/Documents/workspace/code/WeekBlocks` 지우기
