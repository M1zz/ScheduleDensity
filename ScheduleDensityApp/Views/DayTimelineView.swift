//
//  DayTimelineView.swift
//  ScheduleDensityApp
//
//  무지개에서 날짜를 누르면 뜨는 하루 화면 — 0시부터 24시까지 진짜 시계 위에 그린다.
//
//  배치 규칙은 맥앱 '무지개 공방'을 그대로 쓴다 (→ DayTimelineLayout.swift).
//  두 앱이 같은 CloudKit 데이터를 읽는데 배치가 다르면 같은 하루가 두 모양으로 보인다.
//   - 고정 루틴(수면·출근·운동)이 정해진 시각에 깔려 하루의 뼈대가 된다.
//   - 그 날 하기로 올려둔 할 일은 시간대(아침 6·오후 12·저녁 18·심야 23)를 원점 삼아
//     남은 빈 자리 중 가장 가까운 곳에 통째로 들어간다.
//   - 식사 같은 주간 쿼터는 활동 구간에 균등 분산되고 겹침을 허용한다.
//
//  무지개 일정(Event)에는 시작 시각이 없다. 같은 방식으로 낮 한가운데를 원점 삼아
//  남은 자리에 넣되 점선으로 그린다 — 그 시각은 정해진 게 아니라 짐작이니까.
//  넣을 자리가 없으면 지우지 않고 아래에 따로 세운다. 안 들어간다는 사실이 곧 답이다.
//
//  **모양도 맥의 일간(DayScheduleView)을 따른다 — 알약 타임라인.**
//  일정마다 색 알약(루틴 아이콘·계획 첫 글자)을 한 줄 등뼈 위에 세우고, 옆에 시각·제목을 적는다.
//  알약 사이의 빈 시간은 앞 일정 색에서 다음 일정 색으로 번지는 선으로 잇는다.
//  아이폰은 맥 계획표를 읽기만 하므로 체크는 누르는 단추가 아니라 찍힌 표시로만 선다.
//

import SwiftUI
import LeeoKit
import SwiftData
import UIKit
import UniformTypeIdentifiers

struct DayTimeAnalysisView: View {
    let date: Date
    @Bindable var viewModel: ScheduleViewModel
    /// 전날·다음 날로 넘기는 단추. 0이면 오늘로. 하루 화면은 '하루' 탭에만 선다 —
    /// 무지개에서 날짜를 눌러도 시트로 덮지 않고 이 탭으로 넘어온다.
    let onStep: (Int) -> Void
    /// 할 일을 끌어다 놓을 수 있는가 — '오늘' 화면의 타임라인 모드 (→ TodayModesView).
    var acceptsTodoDrops: Bool = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 끌고 있는 할 일이 놓일 시각. 시각 칸에 선 하나로 보인다.
    @State private var dropHour: Double?
    /// 방금 놓았거나 옮긴 블록. 잠깐 '되돌리기'가 서고, 그 뒤에는 블록을 눌러 고친다.
    @State private var undo: PlacementUndo?
    /// 길게 눌러 들고 있는 블록과 그것이 놓일 시각. 손을 떼거나 끊기면 스스로 비워진다.
    @State private var moving: MovingBlock?
    /// 카드에서 '시간 바꾸기'를 누른 블록.
    @State private var retiming: MoveTarget?

    // 글씨가 본문 크기라 치수도 글자 크기 설정을 따라 함께 늘어난다 — 글씨만 커지면 줄이 넘친다.
    /// 한 시간의 키. 시각 한 줄과 제목 한 줄이 한 시간 블록 안에 다 들어간다.
    @ScaledMetric(relativeTo: .body) private var hourHeight: CGFloat = 60
    /// 왼쪽 시각 글씨가 서는 폭.
    @ScaledMetric(relativeTo: .body) private var gutter: CGFloat = 62
    /// 알약의 폭. 아이콘 하나가 가운데 들어가는 크기.
    static let pillWidth: CGFloat = 34
    /// 한 줄(알약 + 시각·제목)이 차지하는 가장 작은 키. 15분짜리도 이만큼은 선다.
    @ScaledMetric(relativeTo: .body) private var minRowHeight: CGFloat = 46
    /// 본문 글씨 한 줄의 키 — 시각 글씨를 선 가운데에 맞출 때.
    @ScaledMetric(relativeTo: .body) private var clockLine: CGFloat = 20

    /// 살짝 넘쳤다가 제자리로 — 맥의 `Motion.squish`와 같은 결.
    private static let squish = Animation.spring(response: 0.3, dampingFraction: 0.82)
    /// 늘어나는 다리 — squish보다 조금 더 출렁여 떡처럼 늘었다 멎는다.
    private static let stretch = Animation.spring(response: 0.46, dampingFraction: 0.62)

    /// 맥과 같은 설정 이름 — 하루 양끝의 수면을 접어 가운데를 넓게 본다.
    @AppStorage("hideSleepInTimeline") private var hideSleep = true

    @State private var day = DayContent()
    @State private var nowHour: Double = 0
    /// 일정이 다 드러났는가. 하루가 설 때 위에서부터 하나씩 톡톡 선다.
    @State private var drawn = false
    /// 눌러 본 일정. 알약이 좁아 제목이 잘려도 이 카드에서는 다 읽힌다.
    @State private var inspected: DetailSubject?
    /// 상세 카드에서 '수정'을 누른 무지개 일정 (→ AddEventView).
    @State private var editingEvent: Event?

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        header
                        if !day.allDay.isEmpty { allDayStrip }
                        if !day.carried.isEmpty { carriedSection }
                        if day.isAvailable {
                            clock
                        } else {
                            unavailableNotice
                        }
                        if !day.pickups.isEmpty { pickupSection }
                        if !day.unplaced.isEmpty { overflow }
                        // 남는 시간은 하루를 다 본 **맨 아래**에 (맥과 같은 자리) — 위에 있을 때는 시계보다 먼저 숫자가 읽혔다.
                        if day.isAvailable { freePill }
                        // 점선 알약이 선 날에만 그 뜻을 적는다.
                        if day.isAvailable, day.segments.contains(where: { $0.isFlexible }) { footnote }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 32)
                }
                .task {
                    nowHour = Self.currentHour()
                    day = load()
                    // 알약이 먼저 자리에 선 다음 드러나야 차례로 튀어 오른다.
                    try? await Task.sleep(for: .milliseconds(30))
                    drawn = true
                    guard isToday else { return }
                    try? await Task.sleep(for: .milliseconds(320))
                    withAnimation { proxy.scrollTo(Self.nowID, anchor: .center) }
                }
                .onChange(of: hideSleep) { _, _ in
                    withAnimation(Self.squish) { day = load() }
                }
                .onReceive(Timer.publish(every: 60, on: .main, in: .common).autoconnect()) { _ in
                    nowHour = Self.currentHour()
                }
            }
            .overlay(alignment: .bottom) { undoPlacement }
            .navigationTitle(formatDateFull(date))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        hideSleep.toggle()
                    } label: {
                        Image(systemName: hideSleep ? "moon.zzz" : "moon.zzz.fill")
                    }
                    .accessibilityLabel(hideSleep ? "수면 시간 펴기" : "수면 시간 접기")
                    .accessibilityInputLabels([Text(hideSleep ? "수면 시간 펴기" : "수면 시간 접기"), Text("수면")])
                }
                // '오늘' 단추는 뺐다 (맥과 같은 정리) — 앱으로 돌아오면 오늘로 오고(→ DayTab), 머리말의 요일을 눌러도 오늘로.
                ToolbarItemGroup(placement: .navigationBarTrailing) {
                    Button { onStep(-1) } label: { Image(systemName: "chevron.backward") }
                        .accessibilityLabel("전날")
                        .accessibilityInputLabels([Text("전날"), Text("이전")])
                    Button { onStep(1) } label: { Image(systemName: "chevron.forward") }
                        .accessibilityLabel("다음 날")
                        .accessibilityInputLabels([Text("다음 날"), Text("다음")])
                }
            }
            .sheet(item: $inspected) { subject in
                SegmentDetailCard(subject: subject,
                                  onStartTimer: subject.segment.flatMap { seg in
                                      isPast(seg) ? nil : {
                                          inspected = nil
                                          startTimer(for: seg)
                                      }
                                  },
                                  onEdit: subject.event.map { event in
                                      {
                                          inspected = nil
                                          editingEvent = event
                                      }
                                  },
                                  onRetime: subject.move.map { target in
                                      {
                                          inspected = nil
                                          retiming = target
                                      }
                                  },
                                  onReturnToTodos: subject.returnable.map { id in
                                      {
                                          inspected = nil
                                          returnToTodos(id)
                                      }
                                  })
                // 적힌 것이 없으면 낮게, 있으면 반쯤 — 더 길면 끌어 올려 다 읽는다.
                .presentationDetents(subject.details.isEmpty ? [.height(280 + (subject.returnable == nil ? 0 : 60) + (subject.move == nil ? 0 : 60)), .medium] : [.medium, .large])
                .presentationDragIndicator(.visible)
            }
            .sheet(item: $retiming) { target in
                RetimeSheet(target: target) { hour in moveBlock(target.id, to: hour) }
                    .presentationDetents([.height(400)])
                    .presentationDragIndicator(.visible)
            }
            .sheet(item: $editingEvent, onDismiss: { day = load() }) { event in
                AddEventView(viewModel: viewModel, eventToEdit: event)
            }
        }
    }

    private static let nowID = "day.now"

    // MARK: - 머리말

    /// '오늘' 배지 바탕. 시스템 빨강은 흰 글자와 3.4~3.6:1 이라 작은 글자에 모자란다 —
    /// 같은 색조에서 밝기만 낮춰 두 화면 모두 4.5:1 을 넘긴다 (#DE332A · #D93B31).
    private static let todayBadgeRed = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 217/255, green: 59/255, blue: 49/255, alpha: 1)
        : UIColor(red: 222/255, green: 51/255, blue: 42/255, alpha: 1) })

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .center, spacing: 8) {
                Text(formatWeekday(date))
                    .scaledFont(size: 20, weight: .bold, design: .rounded)
                    .foregroundStyle(isToday ? Color.red : .primary)
                    // 다른 날을 보고 있으면 요일을 눌러 오늘로 돌아온다 ('오늘' 단추 대신).
                    .onTapGesture { if !isToday { onStep(0) } }
                    .accessibilityAddTraits(isToday ? [] : .isButton)
                    .accessibilityHint(isToday ? Text(verbatim: "") : Text("오늘로 돌아갑니다"))
                if isToday {
                    Text("오늘")
                        .scaledFont(size: 11, weight: .bold, design: .rounded)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(Self.todayBadgeRed))
                }
                Spacer()
            }
        }
    }

    // 숫자는 표의 칸이 아니라 말랑한 알약 한마디로 읽힌다 (맥의 '남은 시간' 알약과 같은 결).
    // 하루에 못 들어간 것이 있으면 빨강 — 맥의 '남은 시간' 알약과 같은 규칙.
    // 차 있는 시간 · 가동률은 이 숫자를 뒤집어 말한 것이라 알약은 이것 하나만 둔다.
    private var freePill: some View {
        statPill(icon: day.isOverbooked ? "exclamationmark.circle.fill" : "hourglass",
                 label: String(localized: "남는 시간"), value: formatHours(day.freeHours),
                 tint: day.isOverbooked ? .red : (day.freeHours < 1 ? .orange : .accentColor))
            .frame(maxWidth: .infinity, alignment: .center)
            .padding(.top, 4)
    }

    private func statPill(icon: String, label: String, value: String, tint: Color) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .scaledFont(size: 11, weight: .bold)
            Text(label)
                .scaledFont(size: 12, weight: .medium, design: .rounded)
                .opacity(0.8)
            Text(value)
                .scaledFont(size: 13, weight: .bold, design: .rounded)
                .monospacedDigit()
                .contentTransition(.numericText())
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(tint.opacity(0.12), in: Capsule())
        .animation(.snappy(duration: 0.25), value: value)
        .accessibilityElement(children: .combine)
    }

    // MARK: - 종일

    /// **종일.** 시간을 차지하지 않는 블록은 시계 위가 아니라 머리 밑 한 줄에 선다 (→ PlanBlock.isAllDay).
    /// 맥 일간의 '종일' 줄과 같은 모양이다. 아이폰은 읽기만 한다 — 다듬거나 시각을 주는 것은 맥에서.
    private var allDayStrip: some View {
        HStack(spacing: 8) {
            Text("종일")
                .font(.body.weight(.semibold))
                .foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(day.allDay) { item in
                        allDayChip(item)
                    }
                }
            }
            .scrollClipDisabled()
        }
    }

    /// 종일 한 알. 배경(공휴일·휴가)은 회색 달력, 할 일은 무지개 색 체크리스트.
    private func allDayChip(_ item: AllDayItem) -> some View {
        HStack(spacing: 5) {
            Image(systemName: item.isBackground ? "calendar" : "checklist")
            Text(item.title)
                .lineLimit(1)
            if !item.isBackground {
                Text("오늘 안에")
                    .opacity(0.7)
            }
        }
        .font(.body.weight(.medium))
        .foregroundStyle(item.isBackground ? Color.primary.opacity(0.75) : item.color)
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background((item.isBackground ? Color.secondary : item.color).opacity(0.14), in: Capsule())
        .contentShape(Capsule())
        // 종일도 눌러서 무엇이 적혀 있는지 본다 — 시계 위 알약과 같은 카드.
        .onTapGesture { inspected = day.subject(forAllDay: item) }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }

    // MARK: - 하루

    private var clock: some View {
        let window = day.window
        let segs = day.segments
        // 나란히 설 칸을 나누는 건 루틴·계획 블록, 그리고 빈 자리에 놓인 일정뿐이다. 루틴 안 일정과
        // 다른 일정 위에 겹친 끼니는 칸을 따로 갖지 않고 오른쪽에 얹힌다 — 회사 9시간이 끼니 한 번
        // 때문에 반쪽이 되지 않게.
        let base = segs.filter { !$0.isNested && !$0.isFlexible }
        // 얹히는 것들은 한 번만 가려 둔다 — 아래 `frame(for:)`이 조각마다 다시 세면 O(n²)가 두 번이다.
        let overlays = Set(segs.filter { Self.overlaysOther($0, base: base) }.map(\.id))
        let laned = segs.filter { !overlays.contains($0.id) }
        let lanes = Self.lanes(laned)
        // 같은 id 의 조각이 둘일 수 있다(같은 일정이 겹쳐 그려질 때) — 앞선 자리를 쓴다.
        // uniqueKeysWithValues 는 키가 겹치면 앱을 죽인다(맥 1.1.14 가 켜자마자 죽던 자리).
        let order = Dictionary(segs.sorted { $0.start < $1.start }.enumerated().map { ($1.id, $0) },
                               uniquingKeysWith: { first, _ in first })

        return GeometryReader { geo in
            let trackWidth = max(40, geo.size.width - gutter)
            ZStack(alignment: .topLeading) {
                hourGrid(window: window, width: geo.size.width)

                // **하루는 한 줄이다.** 알약과 알약 사이의 빈 시간은 앞 일정의 색에서 다음 일정의 색으로
                // 번지는 선으로 잇는다. 하루의 처음과 끝은 투명하게 스러진다.
                ForEach(connectors(laned, lanes: lanes, window: window)) { c in
                    connectorView(c)
                }

                ForEach(segs) { seg in
                    if let box = frame(for: seg, window: window, overlays: overlays,
                                       lanes: lanes, trackWidth: trackWidth) {
                        let i = order[seg.id] ?? 0
                        let movable = day.moveTarget(for: seg)
                        DaySegmentRow(segment: seg,
                                      size: box.size,
                                      symbol: day.icon(for: seg),
                                      status: day.status(for: seg),
                                      isPast: isPast(seg))
                            // 초점 이동: 눌러 본 일정만 선명하고 나머지는 물러난다 — 아래 카드가 무엇의 것인지 보인다.
                            .leeoFocus(inspected?.segment?.id == seg.id, active: inspected?.segment != nil)
                            // 누르면 무슨 일인지부터 보인다 — 칸이 좁으면 알약만 서서, 바로 타이머가 서면
                            // 무엇을 눌렀는지 알 길이 없었다. 타이머는 그 카드에서 켠다 (→ TimerView.swift).
                            .contentShape(Rectangle())
                            .onTapGesture { inspected = day.subject(for: seg) }
                            .accessibilityAddTraits(.isButton)
                            .accessibilityAction { inspected = day.subject(for: seg) }
                            // 길게 눌러 들면 다른 시각으로 옮긴다. 그냥 쓸면 화면이 넘어간다 (→ LiftAndDrag).
                            .modifier(LiftAndDrag(
                                isEnabled: movable != nil,
                                onDrag: { dy in drag(movable, segmentID: seg.id, by: dy, window: window) },
                                onEnd: { dy in drop(movable, by: dy, window: window) }))
                            .accessibilityActions {
                                if let movable { Button("시간 바꾸기") { retiming = movable } }
                            }
                            // 들고 있는 동안 제자리의 것은 흐려진다 — 놓일 자리는 점선 블록이 말한다.
                            .opacity(moving?.segmentID == seg.id ? 0.3 : 1)
                            .offset(x: gutter + box.minX, y: box.minY)
                            .zIndex(seg.isNested || seg.isFlexible ? 2 : 1)
                            // 하루가 설 때 위에서부터 하나씩 톡톡 튀어 오른다.
                            .scaleEffect(drawn ? 1 : 0.92, anchor: .leading)
                            .opacity(drawn ? 1 : 0)
                            .animation(reduceMotion ? nil : Self.squish.delay(Double(min(i, 16)) * 0.03),
                                       value: drawn)
                    }
                }

                if isToday { nowLine(window: window) }
                if let dropHour {
                    dropLine(hour: dropHour, hours: TodoDragSession.hours, title: TodoDragSession.title, window: window)
                }
                if let moving {
                    dropLine(hour: moving.hour, hours: moving.hours, title: moving.title, window: window)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .contentShape(Rectangle())
            .onDrop(of: [.plainText], delegate: TodoTimeDrop(
                enabled: acceptsTodoDrops,
                hourAt: { y in Self.snap(window.start + Double(y / hourHeight), in: window) },
                hover: { hour in
                    withAnimation(.snappy(duration: 0.15)) { dropHour = hour }
                },
                place: { token, hour in placeTodo(token: token, at: hour) }))
        }
        .frame(height: CGFloat(window.span) * hourHeight + minRowHeight / 2)
        // 아주 큰 글씨에서는 시각 칸이 화면 반을 먹는다 — 시계 안의 글씨는 여기까지만 커진다.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .onChange(of: moving) { old, new in
            // 드는 순간 툭, 15분 칸을 넘을 때마다 딸깍.
            if old == nil, new != nil { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
            else if let old, let new, old.hour != new.hour { UISelectionFeedbackGenerator().selectionChanged() }
        }
    }

    /// 들고 끄는 내내 15분 칸에 붙어, 놓일 시각이 그대로 보인다.
    private func drag(_ target: MoveTarget?, segmentID: String, by dy: CGFloat, window: HourWindow) {
        guard let target else { return }
        moving = MovingBlock(segmentID: segmentID, title: target.title, hours: target.hours,
                             hour: landing(target, dy, in: window))
    }

    /// 손을 뗐다. `dy` 가 nil 이면 전화가 오는 등으로 끊긴 것이라 제자리에 둔다.
    private func drop(_ target: MoveTarget?, by dy: CGFloat?, window: HourWindow) {
        moving = nil
        guard let target, let dy else { return }
        let hour = landing(target, dy, in: window)
        guard abs(hour - target.start) > 0.001 else { return }
        moveBlock(target.id, to: hour)
    }

    private func landing(_ target: MoveTarget, _ dy: CGFloat, in window: HourWindow) -> Double {
        let hour = ((target.start + Double(dy / hourHeight)) * 4).rounded() / 4
        return min(max(window.start, hour), max(window.start, min(window.end, 24) - target.hours))
    }

    /// 15분에 맞춘 시각. 창 밖으로는 안 나간다.
    private static func snap(_ hour: Double, in window: HourWindow) -> Double {
        min(max(window.start, (hour * 4).rounded() / 4), window.end - 0.25)
    }

    /// 끌어 놓을 자리 — **놓이면 설 블록 그대로**, 시작부터 끝까지 그 길이만큼 찬다.
    private func dropLine(hour: Double, hours: Double, title: String?, window: HourWindow) -> some View {
        // 놓을 때처럼 하루 끝을 넘지 않게 앞으로 당긴다 (→ WeekBlocksStore.placeTodo).
        let start = min(hour, max(0, 24 - hours))
        let end = min(24, start + hours)
        let top = y(start, window)
        let height = max(24, y(min(end, window.end), window) - top)
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.accentColor.opacity(0.18))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(Color.accentColor, style: StrokeStyle(lineWidth: 2, dash: [6, 4])))
                .overlay(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: 0) {
                        if let title {
                            Text(title)
                                .font(.body.weight(.semibold))
                                .lineLimit(1)
                        }
                        Text(verbatim: "\(formatClock(start))–\(formatClock(end))")
                            .font(.body)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .frame(height: height)
                .padding(.leading, gutter + 4)
                .padding(.trailing, 6)
                .offset(y: top)
            Text(formatClock(start))
                .font(.system(.body, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color.accentColor, in: Capsule())
                .offset(y: top - clockLine / 2 - 2)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .zIndex(5)
    }

    /// 할 일을 그 시각에 놓는다 — 맥과 함께 쓰는 계획 블록 하나가 선다 (→ WeekBlocksStore.placeTodo).
    private func placeTodo(token: String, at hour: Double) {
        dropHour = nil
        guard let block = WeekBlocksStore.shared.placeTodo(token: token, on: date, at: hour) else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(Self.squish) {
            day = load()
            undo = .placed(block.persistentModelID)
        }
    }

    /// 놓여 있던 블록을 그 시각으로 옮긴다 (→ WeekBlocksStore.moveBlock).
    private func moveBlock(_ id: PersistentIdentifier, to hour: Double) {
        guard let from = WeekBlocksStore.shared.moveBlock(id, to: hour) else { return }
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        withAnimation(Self.squish) {
            day = load()
            undo = .moved(id, from: from)
        }
    }

    /// 방금 한 것을 무른다 — 놓은 것은 할 일로, 옮긴 것은 옮기기 전 자리로.
    private func undoLast(_ last: PlacementUndo) {
        switch last {
        case .placed(let id):
            returnToTodos(id)
        case .moved(let id, let from):
            if WeekBlocksStore.shared.restoreBlock(id, to: from) {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
            }
            withAnimation(Self.squish) {
                undo = nil
                day = load()
            }
        }
    }

    /// 놓은 것을 할 일로 되돌린다. 아래 할 일 줄은 알림을 받고 스스로 다시 선다 (→ TodoRail).
    private func returnToTodos(_ id: PersistentIdentifier) {
        let returned = WeekBlocksStore.shared.returnToTodos(id)
        if returned { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
        withAnimation(Self.squish) {
            undo = nil
            day = load()
        }
    }

    /// 놓거나 옮긴 직후 잠깐 서는 '되돌리기'.
    @ViewBuilder
    private var undoPlacement: some View {
        if let last = undo {
            Button { undoLast(last) } label: {
                Label("되돌리기", systemImage: "arrow.uturn.backward")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.primary)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
                    .background(.regularMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.primary.opacity(0.1), lineWidth: 1))
                    .shadow(color: .black.opacity(0.12), radius: 10, y: 3)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .padding(.bottom, 12)
            .transition(.opacity)
            .task(id: last) {
                try? await Task.sleep(for: .seconds(8))
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.2)) { undo = nil }
            }
        }
    }

    /// 정시마다 옅은 선과 시각 글씨. 모든 시각이 읽혀야 한다 — 3시간마다는 한 단계 더 진하게.
    /// (한때 10pt 에 가장 옅은 회색이라 흰 바탕에서 거의 안 보였다 — 사용자 의견, 2026-12-25)
    private func hourGrid(window: HourWindow, width: CGFloat) -> some View {
        let lo = Int(window.start.rounded(.up)), hi = Int(window.end.rounded(.down))
        return ZStack(alignment: .topLeading) {
            ForEach(Array(stride(from: lo, through: hi, by: 1)), id: \.self) { h in
                HStack(spacing: 8) {
                    Text(formatClock(Double(h)))
                        .font(.system(.body, design: .rounded, weight: h % 3 == 0 ? .semibold : .regular))
                        .monospacedDigit()
                        .foregroundStyle(h % 3 == 0 ? .primary : .secondary)
                        .lineLimit(1)
                        .fixedSize()
                        .frame(width: gutter - 10, alignment: .trailing)
                    Rectangle()
                        .fill(Color.secondary.opacity(0.14))
                        .frame(height: 1)
                        .padding(.leading, Self.pillWidth + 8)
                }
                .offset(y: y(Double(h), window) - clockLine / 2)
            }
        }
        .frame(width: width, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 지금 — 오늘이면 붉은 선 하나와 둥근 시각 알약. 하루 어디까지 왔는지가 이 한 줄로 읽힌다.
    @ViewBuilder
    private func nowLine(window: HourWindow) -> some View {
        if nowHour >= window.start, nowHour <= window.end {
            let top = y(nowHour, window)
            ZStack(alignment: .topLeading) {
                // 스크롤이 찾아갈 자리. offset은 배치를 안 옮기므로 여백으로 실제 높이에 세운다.
                Color.clear
                    .frame(width: 1, height: 1)
                    .padding(.top, top)
                    .id(Self.nowID)

                HStack(spacing: 0) {
                    Text(formatClock(nowHour))
                        .font(.system(.body, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .fixedSize()
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Color.red, in: Capsule())
                        .shadow(color: .red.opacity(0.3), radius: 3, y: 1)
                        .frame(width: gutter - 4, alignment: .trailing)
                    Circle()
                        .fill(Color.red)
                        .frame(width: 8, height: 8)
                        .overlay(Circle().strokeBorder(Color(.systemBackground), lineWidth: 2))
                        .padding(.leading, Self.pillWidth / 2 - 2)
                    Capsule()
                        .fill(Color.red.opacity(0.7))
                        .frame(height: 2)
                }
                .offset(y: top - clockLine / 2 - 2)
                .animation(Self.squish, value: nowHour)
            }
            .allowsHitTesting(false)
            .zIndex(4)
            .accessibilityElement()
            .accessibilityLabel(Text(verbatim: formatClock(nowHour)))
        }
    }

    // MARK: 빈 시간

    /// 알약과 알약 사이를 잇는 다리 한 토막.
    struct Connector: Identifiable {
        let id: String
        let top: CGFloat
        let bottom: CGFloat
        let from: Color
        let to: Color
        /// 실제로 비어 있는 시간(h). 알약이 최소 키만큼 서서 화면의 길이와는 조금 다르다.
        let hours: Double
        /// 빈 시간이 끝나는 시각. 이미 지나간 빈 시간에는 조각을 권하지 않는다.
        var endHour: Double = 24
        /// 위아래 끝이 꽉 찬 알약에 닿는가. 점선 알약(속이 비침)에는 목을 붙이지 않는다.
        var joinsTop = true
        var joinsBottom = true
        /// 지나간 알약에 닿은 끝은 알약처럼 흐리게.
        var dimsTop = false
        var dimsBottom = false
        /// 몇 번째로 드러나는가 — 위쪽 알약이 선 뒤에 늘어난다.
        var order = 0

    }

    /// 등뼈 위에 서는 일정(첫 칸) 사이의 빈자리를 찾는다 (→ 맥 DayScheduleView.connectors).
    ///
    /// 옆 칸으로 밀려난 겹친 일정과 루틴 위에 얹힌 일정은 등뼈 위에 있지 않으므로 잇지 않는다 —
    /// 그것들은 이미 등뼈 위의 어떤 일정과 같은 시각에 있어 빈 시간이 아니다.
    private func connectors(_ laned: [TimeSegment], lanes: [String: Lane], window: HourWindow) -> [Connector] {
        let spine = laned
            .filter { (lanes[$0.id]?.index ?? 0) == 0 }
            .compactMap { seg -> (top: CGFloat, bottom: CGFloat, seg: TimeSegment)? in
                guard let vis = window.clamp(seg.start, seg.end) else { return nil }
                let top = y(vis.start, window)
                return (top, top + max(minRowHeight, y(vis.end, window) - y(vis.start, window) - 3), seg)
            }
            .sorted { $0.top < $1.top }

        let dayTop = y(window.start, window)
        let dayBottom = y(window.end, window)
        guard let first = spine.first else {
            return [Connector(id: "empty", top: dayTop, bottom: dayBottom,
                              from: .secondary, to: .secondary, hours: window.span,
                              endHour: window.end, joinsTop: false, joinsBottom: false)]
        }

        var result: [Connector] = []
        // 하루의 첫머리 — 첫 일정 색이 위에서부터 차오른다.
        if first.top > dayTop + 2 {
            result.append(Connector(id: "head", top: dayTop, bottom: first.top,
                                    from: first.seg.color, to: first.seg.color,
                                    hours: max(0, first.seg.start - window.start),
                                    endHour: first.seg.start, joinsTop: false, joinsBottom: !first.seg.isFlexible,
                                    dimsBottom: isPast(first.seg)))
        }
        var reach = first
        var reachHour = first.seg.end
        for (i, item) in spine.enumerated().dropFirst() {
            if item.top > reach.bottom + 2 {
                result.append(Connector(id: "gap:\(item.seg.id)", top: reach.bottom, bottom: item.top,
                                        from: reach.seg.color, to: item.seg.color,
                                        hours: max(0, item.seg.start - reachHour),
                                        endHour: item.seg.start, joinsTop: !reach.seg.isFlexible, joinsBottom: !item.seg.isFlexible,
                                        dimsTop: isPast(reach.seg), dimsBottom: isPast(item.seg),
                                        order: i))
            }
            if item.bottom >= reach.bottom { reach = item }
            reachHour = max(reachHour, item.seg.end)
        }
        // 하루의 끝머리 — 마지막 일정 색이 아래로 스러진다.
        if dayBottom > reach.bottom + 2 {
            result.append(Connector(id: "tail", top: reach.bottom, bottom: dayBottom,
                                    from: reach.seg.color, to: reach.seg.color,
                                    hours: max(0, window.end - reachHour),
                                    endHour: window.end, joinsTop: !reach.seg.isFlexible, joinsBottom: false,
                                    dimsTop: isPast(reach.seg), order: spine.count))
        }
        return result
    }

    /// 빈 시간 한 토막 — **쫀득하게 늘어난 다리**, 그리고 30분이 넘으면 가운데에 "빈 시간 1시간 30분".
    ///
    /// 가는 선을 알약 밑에 찔러 넣었더니 이음매가 꼬챙이처럼 보였다. 알약에 닿는 끝은 알약 폭으로
    /// 퍼졌다가 오목하게 좁아져 목이 되고, 다음 알약 앞에서 다시 퍼진다 — 떡을 늘인 모양.
    /// 빈 시간이 짧을수록 목이 굵다(덜 늘어났다). 하루가 설 때 위 알약에서 아래로 쭉 늘어난다.
    private func connectorView(_ c: Connector) -> some View {
        let gap = max(0, c.bottom - c.top)
        let radius = Self.pillWidth / 2
        // 알약에 닿는 끝은 알약 반지름만큼 파고들어 둥근 끝을 감싼다. 안 닿는 끝은 그대로.
        // 알약에 안 닿는 끝(하루의 첫머리·끝머리)은 그 자리에서 투명하게 스러진다.
        let tuckTop: CGFloat = c.joinsTop ? radius : 0
        let tuckBottom: CGFloat = c.joinsBottom ? radius : 0
        let height = gap + tuckTop + tuckBottom
        // 목이 퍼지는 길이 — 알약 안(반지름) + 밖으로 조금. 둘이 붙어 있으면 밖 몫이 줄어든다.
        let spread = min(14, gap / 2)
        let flareTop = c.joinsTop ? radius + spread : 0
        let flareBottom = c.joinsBottom ? radius + spread : 0
        // 짧게 비면 굵게, 길게 비면 가늘게 — 4pt까지.
        let neck = 4 + 10 * exp(-gap / 40)

        let end: Double = 0.85, waist: Double = 0.42
        let topOpacity = (c.joinsTop ? end : 0) * (c.dimsTop ? 0.5 : 1)
        let bottomOpacity = (c.joinsBottom ? end : 0) * (c.dimsBottom ? 0.5 : 1)
        let waistTop = (c.joinsTop ? waist : waist * 0.6) * (c.dimsTop ? 0.5 : 1)
        let waistBottom = (c.joinsBottom ? waist : waist * 0.6) * (c.dimsBottom ? 0.5 : 1)
        let upper = height > 0 ? min(0.5, max(flareTop, tuckTop + 6) / height) : 0
        let lower = height > 0 ? max(0.5, 1 - max(flareBottom, tuckBottom + 6) / height) : 1
        let showsLabel = c.hours >= 0.5 && gap >= 30
        // 오늘이면 **지금 선 위쪽은 흐리게** — 이미 흘러가 쓸 수 없는 빈 시간이다 (맥과 같다).
        let pastFraction: Double = {
            guard isToday, height > 0 else { return 0 }
            let topHour = day.window.start + Double((c.top - tuckTop) / hourHeight)
            let span = Double(height / hourHeight)
            return min(1, max(0, (nowHour - topHour) / max(0.01, span)))
        }()

        return ZStack(alignment: .topLeading) {
            GooeyBridge(topFlare: flareTop, bottomFlare: flareBottom, neck: neck)
                .fill(LinearGradient(
                    stops: [
                        .init(color: c.from.opacity(topOpacity), location: 0),
                        .init(color: c.from.opacity(waistTop), location: upper),
                        .init(color: c.to.opacity(waistBottom), location: lower),
                        .init(color: c.to.opacity(bottomOpacity), location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom))
                .mask {
                    LinearGradient(stops: [
                        .init(color: .black.opacity(0.45), location: 0),
                        .init(color: .black.opacity(0.45), location: pastFraction),
                        .init(color: .black, location: pastFraction),
                        .init(color: .black, location: 1),
                    ], startPoint: .top, endPoint: .bottom)
                }
                .frame(width: Self.pillWidth, height: height)
                // 위 알약에서 아래로 쭉 늘어났다가 한 번 출렁이고 멎는다.
                .scaleEffect(x: 1, y: drawn ? 1 : 0.15, anchor: .top)
                .opacity(drawn ? 1 : 0)
                .animation(reduceMotion ? nil : Self.stretch.delay(0.08 + Double(min(c.order, 16)) * 0.03),
                           value: drawn)
                .offset(x: gutter, y: c.top - tuckTop)

            if showsLabel {
                // 오늘의 아직 안 지난 빈 시간이면, 그 안에 들어가는 조각이 몇 개인지 함께 적는다 —
                // 빈 시간이 '비어 있다'에서 '이걸 집을 수 있다'로 읽힌다.
                let fits = isToday && c.endHour > nowHour ? pickupsFitting(hours: c.hours) : 0
                HStack(spacing: 4) {
                    Text("빈 시간 \(formatHours(c.hours))")
                        .foregroundStyle(.secondary)
                    if fits > 0 {
                        Label("조각 \(fits)개", systemImage: "bolt.fill")
                            .labelStyle(.titleAndIcon)
                            .foregroundStyle(Color("OrangeText"))
                    }
                }
                .font(.system(.body, design: .rounded, weight: .medium))
                .lineLimit(1)
                .fixedSize()
                .offset(x: gutter + Self.pillWidth + 10, y: c.top + gap / 2 - clockLine / 2)
                .opacity(drawn ? 1 : 0)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.25).delay(0.2), value: drawn)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: 자리 셈

    private func y(_ hour: Double, _ window: HourWindow) -> CGFloat {
        CGFloat(hour - window.start) * hourHeight
    }

    /// 루틴 안 일정, 다른 일정 위에 겹친 끼니·일정 — 칸을 따로 갖지 않고 오른쪽에 얹힌다.
    private static func overlaysOther(_ seg: TimeSegment, base: [TimeSegment]) -> Bool {
        seg.isNested
            || (seg.isFlexible && base.contains { $0.start < seg.end - 1e-6 && seg.start < $0.end - 1e-6 })
    }

    /// 조각 하나가 놓일 자리 (시각 칸 오른쪽 기준). 창 밖으로 나가면 nil.
    private func frame(for seg: TimeSegment, window: HourWindow, overlays: Set<String>,
                       lanes: [String: Lane], trackWidth w: CGFloat) -> CGRect? {
        guard let vis = window.clamp(seg.start, seg.end) else { return nil }
        let top = y(vis.start, window)
        // 짧은 일도 알약 하나와 글씨 한 줄은 들어간다. 겹칠 몫은 칸 나누기가 미리 셌다.
        let height = max(minRowHeight, y(vis.end, window) - y(vis.start, window) - 3)

        if overlays.contains(seg.id) {
            let x = w * 0.45
            return CGRect(x: x, y: top, width: max(Self.pillWidth, w - x), height: height)
        }
        guard let lane = lanes[seg.id], lane.count > 1 else {
            return CGRect(x: 0, y: top, width: w, height: height)
        }
        let gap: CGFloat = 8
        let columnWidth = (w - gap * CGFloat(lane.count - 1)) / CGFloat(lane.count)
        return CGRect(x: CGFloat(lane.index) * (columnWidth + gap), y: top, width: columnWidth, height: height)
    }

    struct Lane {
        let index: Int
        let count: Int
    }

    /// 겹치는 일정은 옆으로 나란히 세운다. id → (몇 번째 칸, 모두 몇 칸). 맥과 같은 셈이다.
    ///
    /// 서로 이어 겹치는 **묶음마다** 칸 수를 따로 센다 — 오전에 둘이 겹쳤다고 오후 일정까지
    /// 반쪽이 되지 않게.
    /// ⚠️ **화면 높이로 겹침을 재지 않는다.** 짧은 일도 한 줄 키만큼 그리다 보니 "09:00에 끝나는
    ///    일이 화면에서는 09:09까지 뻗는다"는 이유로 다음 일정과 겹친 것으로 세어, 둘이 반쪽씩
    ///    갈라졌다. 겹침은 **시각으로만** 잰다 (맥이 같은 자리에서 같은 결론을 냈다).
    static func lanes(_ segs: [TimeSegment]) -> [String: Lane] {
        var result: [String: Lane] = [:]
        var cluster: [(id: String, lane: Int)] = []
        var laneEnds: [Double] = []
        var clusterEnd = -Double.infinity

        func flush() {
            for item in cluster { result[item.id] = Lane(index: item.lane, count: laneEnds.count) }
            cluster = []
            laneEnds = []
        }

        for seg in segs.sorted(by: { $0.start != $1.start ? $0.start < $1.start : $0.end > $1.end }) {
            if seg.start >= clusterEnd - 1e-6 {
                flush()
                clusterEnd = -Double.infinity
            }
            let lane: Int
            let end = seg.end
            if let open = laneEnds.firstIndex(where: { $0 <= seg.start + 1e-6 }) {
                laneEnds[open] = end
                lane = open
            } else {
                laneEnds.append(end)
                lane = laneEnds.count - 1
            }
            cluster.append((seg.id, lane))
            clusterEnd = max(clusterEnd, end)
        }
        flush()
        return result
    }

    /// 이 조각으로 타이머를 켠다. 하루 화면이 타이머로 가는 단 하나의 문이다.
    private func startTimer(for seg: TimeSegment) {
        let midnight = Calendar.current.startOfDay(for: date)
        let slot = ScheduleSlot(id: ScheduleClock.slotID(seg.id, on: date),
                                title: seg.title,
                                iconName: day.icon(for: seg) ?? "timer",
                                colorHex: day.routineColors[seg.title],
                                start: midnight.addingTimeInterval(seg.start * 3600),
                                end: midnight.addingTimeInterval(seg.end * 3600),
                                isFlexible: seg.isFlexible)
        // 오늘이 아니면 '남은 시간'이라는 말이 성립하지 않는다 — 적힌 길이를 통째로 센다.
        TimerStarter.start(slot: slot, from: isToday ? Date() : slot.start)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    private func isPast(_ segment: TimeSegment) -> Bool {
        isToday && nowHour >= segment.end
    }

    // MARK: - 매여 있는 일

    /// **마감까지 붙잡고 있지만 오늘 시각은 안 정한 덩어리.**
    ///
    /// 무지개는 마감까지 줄을 긋는데 이 시계는 '손대는 날'만 그려서, 9일 뒤 마감인 일이
    /// 그 전 8일 동안 하루 화면 어디에도 없었다. 안 보이면 머리가 대신 들고 있어야 한다.
    /// 그렇다고 시각이 없는 일을 시계에 박으면 거짓이 되므로, 시계 **위에** 따로 걸어 둔다.
    /// 오늘 시간을 먹는 것이 아니니 남는 시간에서는 빼지 않는다.
    private var carriedSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "link")
                    .scaledFont(size: 11, weight: .bold)
                Text("매여 있는 일")
                    .scaledFont(size: 13, weight: .bold, design: .rounded)
                Spacer()
                Text("오늘 시각은 안 정함")
                    .scaledFont(size: 11, design: .rounded)
                    .foregroundStyle(.tertiary)
            }
            .foregroundStyle(.secondary)

            ForEach(day.carried) { item in
                HStack(spacing: 10) {
                    DayGlyph(symbol: nil, title: item.title, color: item.color, size: 28, dashed: true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.title)
                            .scaledFont(size: 14, weight: .semibold, design: .rounded)
                            .lineLimit(3)
                        Text(verbatim: [formatShortDate(item.end), item.stepPhrase]
                            .compactMap { $0 }.joined(separator: " · "))
                            .scaledFont(size: 11, design: .rounded)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 6)
                    dDayPill(item.daysLeft)
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
    }

    /// "D-9". 가까울수록 급한 색 — 사흘 안이면 주황, 내일·오늘이면 빨강.
    private func dDayPill(_ days: Int) -> some View {
        let tint: Color = days <= 1 ? .red : (days <= 3 ? .orange : .secondary)
        return Text(verbatim: days <= 0 ? "D-day" : "D-\(days)")
            .scaledFont(size: 12, weight: .bold, design: .rounded)
            .monospacedDigit()
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(tint.opacity(0.14), in: Capsule())
    }

    // MARK: - 조각

    /// **빈 시간에 집을 수 있는 조각.** 시계에 자리를 잡지 않는다 — 조각은 언제 할지 정하는 일이
    /// 아니라 틈이 나면 집는 일이라서. 대신 빈 시간 다리 옆에 "조각 3개"로 걸리고, 무엇인지는 여기 모인다.
    /// 무엇이 지금 손댈 수 있는 조각인지는 번개 위젯과 같은 규칙이다 (→ TodoWidgetSync.makeFragments).
    private var pickupSection: some View {
        let shown = day.pickups.prefix(5)
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: "bolt.fill")
                    .scaledFont(size: 11, weight: .bold)
                Text("빈 시간에 집을 조각")
                    .scaledFont(size: 13, weight: .bold, design: .rounded)
                Spacer()
            }
            .foregroundStyle(Color("OrangeText"))

            ForEach(shown) { item in
                HStack(spacing: 10) {
                    DayGlyph(symbol: item.isMarked ? "bolt.fill" : "bolt", title: item.title,
                             color: item.color, size: 28, dashed: !item.isMarked)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(item.title)
                            .scaledFont(size: 14, weight: .semibold, design: .rounded)
                            .lineLimit(3)
                        if let parent = item.parentTitle {
                            Text(parent)
                                .scaledFont(size: 11, design: .rounded)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 6)
                    if item.minutes > 0 {
                        Text("\(item.minutes)분")
                            .scaledFont(size: 12, weight: .semibold, design: .rounded)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    if let days = item.daysLeft { dDayPill(days) }
                }
                .accessibilityElement(children: .combine)
            }

            if day.pickups.count > shown.count {
                Text("외 \(day.pickups.count - shown.count)개")
                    .scaledFont(size: 11, design: .rounded)
                    .foregroundStyle(.tertiary)
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.orange.opacity(0.08))
        )
    }

    /// 이만큼의 빈 시간에 통째로 들어가는 조각 수. 시간을 안 잡은 조각은 어디든 들어간다고 본다.
    private func pickupsFitting(hours: Double) -> Int {
        let minutes = Int((hours * 60).rounded())
        return day.pickups.filter { $0.minutes <= minutes }.count
    }

    // MARK: - 못 들어간 일정

    private var overflow: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("하루에 안 들어갔어요", systemImage: "exclamationmark.triangle.fill")
                .scaledFont(size: 15, weight: .semibold, design: .rounded)
                .foregroundStyle(.red)

            ForEach(day.unplaced) { event in
                HStack(spacing: 10) {
                    DayGlyph(symbol: nil, title: event.title, color: event.color, size: 28, dashed: true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(event.title)
                            .scaledFont(size: 15, weight: .semibold, design: .rounded)
                        Text(formatHours(event.hours))
                            .scaledFont(size: 12, design: .rounded)
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }

            Text("빈 자리가 이만큼 남지 않아 아무 데도 못 놓았습니다. 다른 날로 미루거나 시간을 줄여야 해요.")
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.red.opacity(0.08))
        )
    }

    private var unavailableNotice: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("하루 뼈대를 못 읽었어요", systemImage: "icloud.slash")
                .scaledFont(size: 15, weight: .semibold, design: .rounded)
            Text("수면·출근 같은 고정 루틴은 맥앱 ‘무지개 공방’에 적어 둔 것을 iCloud로 읽어 옵니다. iCloud에 로그인되어 있는지 확인해주세요.")
                .font(.body)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
    }

    private var footnote: some View {
        Text("점선 알약은 시각이 정해지지 않은 것입니다 — 빈 자리에 놓아 본 자리예요. 정확한 시각은 맥앱 ‘무지개 공방’에서 끌어 옮길 수 있습니다.")
            .font(.body)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - 읽기

    private var isToday: Bool { Calendar.current.isDateInToday(date) }

    static func currentHour() -> Double {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: Date())
        return Double(parts.hour ?? 0) + Double(parts.minute ?? 0) / 60
    }

    /// 맥에서 읽어 온 하루 + 무지개 일정을 합쳐 한 번만 계산한다.
    private func load() -> DayContent {
        let input = WeekBlocksStore.shared.dayInput(for: date)

        // ⚠️ 뷰모델의 fetchEvents는 맥 계획을 비춘 미러까지 섞어 준다. 그건 계획 블록으로
        //    이미 그려지므로, 여기서는 이 앱에 저장된 일정만 직접 읽는다.
        let stored = storedEvents()
        let ownEvents = stored.filter { $0.occursOn(date: date) }
        let flexible = ownEvents.map { event in
            TimelineLayout.FlexibleEvent(id: event.laneKey,
                                         title: event.title,
                                         hours: max(0.25, event.hoursPerDay),
                                         color: laneColor(for: event))
        }

        // 캘린더 일정은 **적힌 시각 그대로** (→ CalendarMirror.timedEvents). 줄 색은 무지개와 한 벌이다 —
        // 무지개에 그 일정의 줄이 있으면 그 색, 없으면 캘린더 자신의 색.
        let calendarColors = Dictionary(
            viewModel.calendarMirrorEvents().compactMap { e in e.mirrorKey.map { ($0, laneColor(for: e)) } },
            uniquingKeysWith: { first, _ in first })
        // 맥이 이미 계획 블록으로 옮겨 적은 회의는 그 블록이 같은 시각에 서 있다 — 한 번만.
        let planned = ProEntitlement.allows(.calendarImport) ? WeekBlocksStore.shared.plannedCalendarCopies() : .init()
        let fixed = (ProEntitlement.allows(.calendarImport) ? CalendarMirror.shared.timedEvents(on: date, planned: planned) : [])
            .enumerated()
            .map { index, e in
                TimelineLayout.FixedEvent(id: "\(e.key)#\(index)", title: e.title,
                                          start: e.start, end: e.end,
                                          color: calendarColors[e.key] ?? Color(cgColor: e.color))
            }

        var result = TimelineLayout.segments(
            routines: input.fixedRoutines,
            blocks: input.blocks,
            quota: input.quotaRoutines,
            routineStartOverride: input.routineStartOverride,
            quotaPlacement: input.quotaPlacement,
            quotaHidden: input.quotaHidden,
            fixedEvents: fixed,
            flexibleEvents: flexible
        )

        // **무지개와 같은 색으로 칠한다.**
        //
        // 같은 계획이 무지개에서는 제 줄 색(빨강·주황·…)인데 여기서는 파랑 하나였다.
        // 두 화면이 같은 것을 다른 색으로 부르면, 무지개에서 눈에 익은 줄을 하루 화면에서
        // 다시 찾아야 한다. 색은 그 일의 이름표다 — 한 벌이어야 한다.
        //
        // 무지개가 그 계획에 준 색은 **줄(레인) 배정**에서 나온다 (→ ScheduleViewModel.assignLanesToEvents).
        // 그래서 여기서 새로 정하지 않고, 그 날 무지개에 서 있는 미러 일정에서 받아 온다.
        let rainbowColors = planColorsFromRainbow()
        result.segments = result.segments.map { seg in
            guard seg.kind == .planBlock,
                  let color = rainbowColors[Self.blockKey(ofSegment: seg.id)] else { return seg }
            return TimeSegment(id: seg.id, start: seg.start, end: seg.end, color: color,
                               title: seg.title, isRoutine: seg.isRoutine,
                               isFlexible: seg.isFlexible, isNested: seg.isNested,
                               kind: seg.kind, subtitle: seg.subtitle)
        }

        let window = TimelineLayout.visibleWindow(fixedRoutines: input.fixedRoutines,
                                                  blocks: input.blocks,
                                                  fixedEvents: fixed,
                                                  hideSleep: hideSleep)

        // 겹친 시간은 한 번만 센다 (맥과 같은 규칙).
        let occupied = TimelineLayout.unionLength(
            result.segments.filter { !$0.isNested }.map { ($0.start, $0.end) })

        // 알약 속 그림은 루틴이 고른 아이콘. 조각은 이름만 들고 있으므로 이름으로 찾는다.
        var icons: [String: String] = [:]
        var colors: [String: String] = [:]
        for r in input.fixedRoutines + input.quotaRoutines {
            icons[r.name] = r.iconName
            colors[r.name] = paletteHex(r.colorName)
        }

        // 맥에서 찍은 회고 표시와 알약 아이콘. 조각 id는 "block:<블록>:<토막>" 이라 가운데 몫으로 찾는다.
        var statuses: [String: ReviewStatus] = [:]
        var blockIcons: [String: String] = [:]
        for blk in input.blocks {
            let key = String(describing: blk.persistentModelID)
            if let status = blk.reviewStatus { statuses[key] = status }
            blockIcons[key] = blk.symbol
        }

        // 종일 — 시계에 서지 않는 것들 (→ allDayStrip). 배경이 뒤로, 그 안에서는 이름 차례.
        let allDay = input.blocks.filter(\.isAllDay)
            .map { blk -> AllDayItem in
                let key = String(describing: blk.persistentModelID)
                return AllDayItem(id: key, title: blk.title, isBackground: blk.isBackground,
                                  color: rainbowColors[key] ?? (blk.concreteVerified ? .accentColor : .orange))
            }
            .sorted { ($0.isBackground ? 1 : 0, $0.title) < ($1.isBackground ? 1 : 0, $1.title) }
            // 맥에서 오늘만 뺀 루틴 — 맥은 유령 블록으로 남겨 둔다. 여기서는 종일 줄 맨 뒤에 흐리게.
            + input.hiddenRoutines.map { r in
                AllDayItem(id: DayContent.hiddenRoutinePrefix + r.name,
                           title: String(localized: "\(r.name) · 오늘은 뺌"),
                           isBackground: true,
                           color: paletteColor(r.colorName))
            }

        // 할 일 쪽 — 매여 있는 일이 무슨 일인지, 지금 집을 조각이 무엇인지.
        let todos = todoItems()
        let tree = TodoTree(todos)
        let todoByToken = Dictionary(todos.map { ($0.dragToken, $0) }, uniquingKeysWith: { first, _ in first })
        let calendar = Calendar.current
        let day0 = calendar.startOfDay(for: date)
        func daysLeft(_ end: Date) -> Int {
            calendar.dateComponents([.day], from: day0, to: calendar.startOfDay(for: end)).day ?? 0
        }
        func isFragment(_ item: BacklogItem) -> Bool {
            TodoSplitAdvisor.advice(title: item.title, durationHours: item.durationHours,
                                    pick: item.fragmentPick).isFragment
        }

        // 기간 안인데 오늘은 손대는 날이 아닌 줄. 끝낸 일, 쪼개지 않은 조각 하나짜리는 매여 있지 않다.
        // 끝없이 반복하는 일정은 마감이 없어 '매여 있다'가 아니라 습관이다 — 여기 세우면 늘 떠 있는 잡음이 된다.
        var carried: [Carried] = []
        for event in stored where event.spansOn(date: date) && !event.occursOn(date: date) {
            let todo = event.todoToken.flatMap { todoByToken[$0] }
            if let todo {
                if todo.isCompleted { continue }
                if !tree.hasChildren(todo), isFragment(todo) { continue }
            }
            carried.append(Carried(id: event.laneKey,
                                   title: event.title,
                                   color: laneColor(for: event),
                                   end: event.effectiveEndDate(),
                                   daysLeft: daysLeft(event.effectiveEndDate()),
                                   stepPhrase: todo.flatMap { tree.stepProgressPhrase(of: $0) }))
        }
        carried.sort { $0.daysLeft < $1.daysLeft }

        // 조각은 '지금'의 일이라 오늘에만 세운다. 목록 범위는 번개 위젯과 같다 — 이번 주 + 밀린 일.
        var pickups: [Pickup] = []
        if isToday {
            let categories = todoCategories()
            let weekStart = Date().weekStart()
            let deadlineByToken = Dictionary(stored.compactMap { e in e.todoToken.map { ($0, e.effectiveEndDate()) } },
                                             uniquingKeysWith: { first, _ in first })
            var seen = Set<String>()
            let roots = tree.roots.filter {
                !$0.isCompleted && ($0.weekStartDate <= weekStart || calendar.isDate($0.weekStartDate, inSameDayAs: weekStart))
            }
            for root in roots {
                let color = root.categoryID.flatMap { categories[$0] }.map { paletteColor($0.colorName) } ?? .orange
                for step in tree.availableSteps(of: root) where !tree.hasChildren(step) && isFragment(step) {
                    guard seen.insert(step.dragToken).inserted else { continue }
                    pickups.append(Pickup(id: step.dragToken,
                                          title: step.title,
                                          parentTitle: step.dragToken == root.dragToken ? nil : root.title,
                                          color: color,
                                          minutes: Int((max(0, step.durationHours) * 60).rounded()),
                                          isMarked: step.isMarkedNow,
                                          daysLeft: deadlineByToken[root.dragToken].map(daysLeft)))
                }
            }
            // 사람이 표시한 것 → 마감이 가까운 것 → 적어 둔 순서.
            pickups = pickups.enumerated().sorted { l, r in
                if l.element.isMarked != r.element.isMarked { return l.element.isMarked }
                let ld = l.element.daysLeft ?? .max, rd = r.element.daysLeft ?? .max
                if ld != rd { return ld < rd }
                return l.offset < r.offset
            }.map(\.element)
        }

        // 눌렀을 때 상세를 꺼내 올 자리 (→ DayContent.subject).
        var blocksByKey: [String: PlanBlock] = [:]
        for blk in input.blocks { blocksByKey[String(describing: blk.persistentModelID)] = blk }
        var routinesByName: [String: Routine] = [:]
        for r in input.fixedRoutines + input.quotaRoutines + input.hiddenRoutines { routinesByName[r.name] = r }
        var eventsByKey: [String: Event] = [:]
        for e in stored { eventsByKey[e.laneKey] = e }
        let todoTitles = Dictionary(todos.map { ($0.dragToken, $0.title) }, uniquingKeysWith: { first, _ in first })

        let returnable = Set(input.blocks.filter { $0.canReturn(to: todos) }
            .map(\.persistentModelID))

        return DayContent(segments: result.segments,
                          unplaced: result.unplaced,
                          window: window,
                          occupiedHours: occupied,
                          isAvailable: input.isAvailable,
                          routineIcons: icons,
                          routineColors: colors,
                          blockStatuses: statuses,
                          blockIcons: blockIcons,
                          allDay: allDay,
                          carried: carried,
                          pickups: pickups,
                          blocksByKey: blocksByKey,
                          returnable: returnable,
                          routinesByName: routinesByName,
                          eventsByKey: eventsByKey,
                          todoTitles: todoTitles,
                          day: calendar.startOfDay(for: date))
    }

    /// 할 일 전부 — 남이 잠근 채 적은 줄은 뺀다 (할 일 목록과 같은 거름).
    private func todoItems() -> [BacklogItem] {
        guard let context = TodoEventBridge.shared.todoContainer?.mainContext else { return [] }
        let descriptor = FetchDescriptor<BacklogItem>(sortBy: [SortDescriptor(\.sortIndex), SortDescriptor(\.createdAt)])
        return ((try? context.fetch(descriptor)) ?? []).filter(TodoSharing.isVisible)
    }

    /// 분류 id → 분류.
    private func todoCategories() -> [String: BacklogCategory] {
        guard let context = TodoEventBridge.shared.todoContainer?.mainContext else { return [:] }
        let all = (try? context.fetch(FetchDescriptor<BacklogCategory>())) ?? []
        return Dictionary(all.map { ($0.uuid, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// 이 앱에 저장된 일정만.
    private func storedEvents() -> [Event] {
        guard let context = TodoEventBridge.shared.eventContainer?.mainContext else { return [] }
        let descriptor = FetchDescriptor<Event>(sortBy: [SortDescriptor(\.startDate)])
        return (try? context.fetch(descriptor)) ?? []
    }

    /// 그 날 무지개에 서 있는 계획들의 색 (출처 블록의 이름 → 줄 색).
    ///
    /// 맥 계획은 무지개에 '미러 일정'으로 서고, 줄 색은 거기서 이미 정해져 있다.
    /// 미러와 조각은 **같은 출처 블록의 이름**을 들고 있으므로 그것으로 맞춘다
    /// (→ WeekBlocksStore.loadVisualEvents, DayTimelineLayout.blockID) — 제목으로 맞추면
    /// 같은 제목의 두 계획이 한 색으로 뭉친다.
    private func planColorsFromRainbow() -> [String: Color] {
        var result: [String: Color] = [:]
        for event in viewModel.mirrorEvents() where event.occursOn(date: date) {
            guard let key = event.mirrorKey else { continue }
            result[Self.blockKey(ofMirror: key)] = laneColor(for: event)
        }
        return result
    }

    /// 조각 id `"block:<블록>:<토막>"` → `<블록>`.
    static func blockKey(ofSegment id: String) -> String {
        for prefix in ["block:", "nested:"] where id.hasPrefix(prefix) {
            let body = id.dropFirst(prefix.count)
            guard let cut = body.lastIndex(of: ":") else { return String(body) }
            return String(body[..<cut])
        }
        return id
    }

    /// 미러 이름표 `"wb:<블록>"` → `<블록>`.
    static func blockKey(ofMirror key: String) -> String {
        key.hasPrefix("wb:") ? String(key.dropFirst(3)) : key
    }

    private func laneColor(for event: Event) -> Color {
        if let lane = viewModel.eventLaneAssignments[event.laneKey],
           lane >= 0, lane < ScheduleViewModel.laneColors.count,
           let color = Color(hex: ScheduleViewModel.laneColors[lane]) {
            return color
        }
        return .blue
    }

    struct Carried: Identifiable {
        let id: String
        let title: String
        let color: Color
        let end: Date
        let daysLeft: Int
        /// "3단계 중 2번째". 할 일로 가져와 쪼갠 일에만.
        let stepPhrase: String?
    }

    struct Pickup: Identifiable {
        let id: String
        let title: String
        /// 무슨 일의 일부인지. 안 쪼갠 줄이면 nil.
        let parentTitle: String?
        let color: Color
        /// 0이면 시간을 안 잡은 조각.
        let minutes: Int
        /// 사용자가 '바로 하면 되는 일'로 표시했나.
        let isMarked: Bool
        /// 이 조각이 속한 일의 마감까지 남은 날.
        let daysLeft: Int?
    }

    /// 계산해 둔 하루.
    /// 종일 한 알.
    struct AllDayItem: Identifiable {
        let id: String
        let title: String
        let isBackground: Bool
        let color: Color
    }

    struct DayContent {
        var segments: [TimeSegment] = []
        var unplaced: [TimelineLayout.FlexibleEvent] = []
        var window: HourWindow = .full
        var occupiedHours: Double = 0
        var isAvailable = false
        /// 루틴 이름 → 아이콘.
        var routineIcons: [String: String] = [:]
        /// 루틴 이름 → 색(hex). 타이머가 그 루틴 색으로 서게 한다.
        var routineColors: [String: String] = [:]
        /// 계획 블록 id → 맥에서 찍은 회고 표시.
        var blockStatuses: [String: ReviewStatus] = [:]
        /// 계획 블록 id → 알약 아이콘 (→ PlanBlock.symbol, 맥과 같은 그림).
        var blockIcons: [String: String] = [:]
        /// 시계에 서지 않는 종일 블록.
        var allDay: [AllDayItem] = []
        /// 마감까지 매여 있지만 오늘 시각은 없는 덩어리.
        var carried: [Carried] = []
        /// 오늘 빈 시간에 집을 수 있는 조각.
        var pickups: [Pickup] = []
        /// 눌렀을 때 상세를 꺼내 오는 자리. 블록 id → 블록, 루틴 이름 → 루틴, 일정 레인 키 → 일정.
        var blocksByKey: [String: PlanBlock] = [:]
        /// 할 일로 되돌려도 잃는 것이 없는 블록들 (→ PlanBlock.canReturn).
        var returnable: Set<PersistentIdentifier> = []
        var routinesByName: [String: Routine] = [:]
        var eventsByKey: [String: Event] = [:]
        /// 할 일 토큰 → 제목. 일정에 이어진 할 일을 말할 때.
        var todoTitles: [String: String] = [:]
        /// 이 내용이 그린 날 (0시). 장기 플랜의 그날 회차를 찾을 때.
        var day: Date = Calendar.current.startOfDay(for: Date())

        /// 시계 위 알약 하나를 눌렀을 때 카드에 세울 것.
        func subject(for seg: TimeSegment) -> DetailSubject {
            var subject = DetailSubject(id: seg.id, title: seg.title, subtitle: seg.subtitle,
                                        color: seg.color, symbol: icon(for: seg), dashed: seg.isFlexible,
                                        timeText: "\(formatClock(seg.start))–\(formatClock(seg.end)) · \(formatHours(seg.hours))",
                                        status: status(for: seg), segment: seg)
            switch seg.kind {
            case .planBlock:
                if let blk = blocksByKey[DayTimeAnalysisView.blockKey(ofSegment: seg.id)] {
                    subject.details = Self.details(of: blk)
                    subject.returnable = returnable.contains(blk.persistentModelID) ? blk.persistentModelID : nil
                    subject.move = moveTarget(for: seg)
                }
            case .routine, .quota:
                if let r = routinesByName[seg.title] { subject.details = Self.details(of: r) }
            case .rainbowEvent:
                let key = seg.id.hasPrefix("event:") ? String(seg.id.dropFirst("event:".count)) : seg.id
                if let e = eventsByKey[key] {
                    subject.details = details(of: e)
                    subject.event = e
                }
            case .calendarEvent:
                subject.details = [DetailLine(icon: "calendar", label: String(localized: "출처"),
                                              value: String(localized: "캘린더 일정"))]
            }
            return subject
        }

        /// 이 알약이 아이폰에서 옮길 수 있는 계획 블록이면 그 블록과 지금 자리 (→ PlanBlock.canMove).
        func moveTarget(for seg: TimeSegment) -> MoveTarget? {
            guard seg.kind == .planBlock,
                  let blk = blocksByKey[DayTimeAnalysisView.blockKey(ofSegment: seg.id)], blk.canMove else { return nil }
            // 시각 없이 시간대로만 서 있던 블록은 지금 그려진 자리에서 출발한다.
            return MoveTarget(id: blk.persistentModelID, title: blk.title,
                              start: blk.startHour >= 0 ? blk.startHour : seg.start, hours: blk.durationHours)
        }

        /// 종일 칩 하나를 눌렀을 때.
        /// 맥에서 그날만 뺀 루틴의 종일 칩 id 앞머리.
        static let hiddenRoutinePrefix = "hiddenRoutine:"

        func subject(forAllDay item: AllDayItem) -> DetailSubject {
            if item.id.hasPrefix(Self.hiddenRoutinePrefix) {
                let name = String(item.id.dropFirst(Self.hiddenRoutinePrefix.count))
                let routine = routinesByName[name]
                var subject = DetailSubject(id: "allday:\(item.id)", title: name, subtitle: nil,
                                            color: item.color, symbol: routine?.iconName ?? "repeat", dashed: true,
                                            timeText: String(localized: "맥에서 오늘은 뺀 루틴"),
                                            status: nil, segment: nil)
                if let routine { subject.details = Self.details(of: routine) }
                return subject
            }
            var subject = DetailSubject(id: "allday:\(item.id)", title: item.title, subtitle: nil,
                                        color: item.isBackground ? .secondary : item.color,
                                        symbol: item.isBackground ? "calendar" : "checklist", dashed: false,
                                        timeText: item.isBackground ? String(localized: "종일 · 배경") : String(localized: "종일 · 오늘 안에"),
                                        status: nil, segment: nil)
            if let blk = blocksByKey[item.id] {
                subject.status = blk.reviewStatus
                subject.details = Self.details(of: blk)
                subject.returnable = returnable.contains(blk.persistentModelID) ? blk.persistentModelID : nil
            }
            return subject
        }

        /// 맥에서 블록에 적어 둔 것. 빈 칸은 세우지 않는다.
        static func details(of blk: PlanBlock) -> [DetailLine] {
            var lines: [DetailLine] = []
            func add(_ icon: String, _ label: String, _ value: String?) {
                guard let value, !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                lines.append(DetailLine(icon: icon, label: label, value: value))
            }
            add("target", String(localized: "성공 기준"), blk.successCriteria)
            add("shippingbox", String(localized: "산출물"), blk.deliverable)
            add("arrow.uturn.forward", String(localized: "다음 첫 동작"), blk.nextAction)
            add("text.bubble", String(localized: "회고 메모"), blk.reviewNote)
            if blk.withinRoutine {
                add("square.stack", String(localized: "자리"), String(localized: "루틴 시간 안에서"))
            }
            if blk.calendarEventID != nil {
                add("calendar", String(localized: "출처"), String(localized: "캘린더에서 가져옴"))
            }
            return lines
        }

        static func details(of r: Routine) -> [DetailLine] {
            var lines = [DetailLine(icon: "repeat", label: String(localized: "반복"), value: r.scheduleDescription)]
            func add(_ icon: String, _ label: String, _ value: String) {
                guard !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
                lines.append(DetailLine(icon: icon, label: label, value: value))
            }
            add("note.text", String(localized: "실행 메모"), r.executionNotes)
            add("exclamationmark.triangle", String(localized: "실패할 장면"), r.premortemFailScenario)
            add("shield", String(localized: "막는 법"), r.premortemPrevention)
            return lines
        }

        func details(of e: Event) -> [DetailLine] {
            var lines: [DetailLine] = []
            let period = e.isInfinite
                ? String(localized: "\(e.startDate.formatted(template: "yMMMd"))부터 끝없이")
                : "\(e.startDate.formatted(template: "yMMMd")) – \(e.endDate.formatted(template: "yMMMd"))"
            lines.append(DetailLine(icon: "calendar", label: String(localized: "기간"), value: period))
            lines.append(DetailLine(icon: "clock", label: String(localized: "하루에"), value: formatHours(e.hoursPerDay)))
            let sessions = e.sessions
            if let i = sessions.firstIndex(where: { RainbowEvent.day($0.date) == day }) {
                // 이날의 회차 — 이름 · 시간 · 메모.
                let s = sessions[i]
                let note = s.note.isEmpty ? "" : " · \(s.note)"
                // 맥에서 시각을 정했으면 몇 시간 대신 시작 ~ 끝 시각.
                lines.append(DetailLine(icon: "list.number", label: String(localized: "회차"),
                                        value: "\(s.displayTitle(index: i)) · \(s.timeRangeText ?? formatHours(s.hours))\(note)"))
            } else if !sessions.isEmpty {
                lines.append(DetailLine(icon: "list.number", label: String(localized: "회차"),
                                        value: String(localized: "\(sessions.count)개")))
            } else if e.weeklyPattern != nil {
                lines.append(DetailLine(icon: "square.grid.3x3", label: String(localized: "요일"),
                                        value: String(localized: "5주 패턴")))
            } else if let days = e.selectedWeekdays, !days.isEmpty, days.count < 7 {
                let symbols = Calendar.current.veryShortWeekdaySymbols
                // 월요일부터 — 1=일요일이라 일요일을 맨 뒤로.
                let ordered = days.sorted { ($0 + 5) % 7 < ($1 + 5) % 7 }
                let every = e.repeatWeeks > 1 ? RainbowEvent.repeatLabel(e.repeatWeeks) + " " : ""
                lines.append(DetailLine(icon: "square.grid.3x3", label: String(localized: "요일"),
                                        value: every + ordered.compactMap { (1...7).contains($0) ? symbols[$0 - 1] : nil }
                                            .joined(separator: "·")))
            } else if e.repeatWeeks > 1 {
                lines.append(DetailLine(icon: "square.grid.3x3", label: String(localized: "요일"),
                                        value: RainbowEvent.repeatLabel(e.repeatWeeks)))
            }
            lines.append(DetailLine(icon: "flag", label: String(localized: "중요도"), value: e.importance.displayName))
            if let token = e.todoToken, let title = todoTitles[token] {
                lines.append(DetailLine(icon: "checklist", label: String(localized: "이어진 할 일"), value: title))
            }
            let skipped = e.getFutureExceptions().count
            if skipped > 0 {
                lines.append(DetailLine(icon: "calendar.badge.minus", label: String(localized: "빼 둔 날"),
                                        value: String(localized: "앞으로 \(skipped)일")))
            }
            return lines
        }

        var freeHours: Double { max(0, 24 - occupiedHours) }
        var load: Double { occupiedHours / 24 }
        /// 하루에 다 못 들어갔나 — 못 들어간 일정이 있거나, 하루가 꽉 찼다.
        var isOverbooked: Bool { !unplaced.isEmpty || occupiedHours >= 24 }

        func icon(for seg: TimeSegment) -> String? {
            switch seg.kind {
            case .routine, .quota: routineIcons[seg.title]
            // 계획 블록도 아이콘이다. 한때 첫 글자였는데, 글자 하나로는 무엇인지가 안 읽혔다 (맥이 먼저 바꿨다).
            case .planBlock: blockIcons[DayTimeAnalysisView.blockKey(ofSegment: seg.id)]
            case .rainbowEvent: nil
            case .calendarEvent: "calendar"
            }
        }

        func status(for seg: TimeSegment) -> ReviewStatus? {
            guard seg.kind == .planBlock else { return nil }
            return blockStatuses[DayTimeAnalysisView.blockKey(ofSegment: seg.id)]
        }
    }

    // MARK: - 글자

    private func formatDateFull(_ date: Date) -> String {
        // 형식은 템플릿으로만 말한다 — 낱말과 순서는 기기 언어가 정한다.
        return date.formatted(template: "MMMd")
    }

    /// "9월 26일까지".
    private func formatShortDate(_ date: Date) -> String {
        String(localized: "\(formatDateFull(date))까지")
    }

    private func formatWeekday(_ date: Date) -> String {
        // 형식은 템플릿으로만 말한다 — 낱말과 순서는 기기 언어가 정한다.
        return date.formatted(template: "EEEE")
    }
}

// MARK: - 한 줄

/// 알약 + 시각·제목 + (찍혀 있으면) 둥근 체크. 맥 일간의 한 줄과 같은 모양이다.
private struct DaySegmentRow: View {
    let segment: TimeSegment
    let size: CGSize
    let symbol: String?
    let status: ReviewStatus?
    /// 지나간 일정은 알약의 색만 흐려진다. 글씨는 끝난 뒤에도 읽혀야 하므로 그대로 둔다.
    let isPast: Bool

    /// 알약 폭은 시계가 정한다 — 여기서 따로 적으면 다리 이음매가 틀어진다.
    private static let pillWidth = DayTimeAnalysisView.pillWidth
    /// 본문 글씨 한 줄의 키 — 제목이 몇 줄 들어가는지 셀 때.
    @ScaledMetric(relativeTo: .body) private var line: CGFloat = 21

    private var done: Bool { status == .done }

    var body: some View {
        // 넓으면 알약 + 시각·제목 + 표시, 좁으면 알약 + 제목, 아주 좁으면 알약만.
        // 겹친 일정이 나란히 서면 칸이 좁아진다. 두 글자라도 보이면 무엇인지 짐작이 서므로 문턱을 낮춘다.
        let showsText = size.width >= Self.pillWidth + 22
        let showsTime = size.width >= Self.pillWidth + 130
        let showsStatus = status != nil && size.width >= Self.pillWidth + 90

        HStack(alignment: .top, spacing: size.width < Self.pillWidth + 80 ? 5 : 10) {
            pill

            if showsText {
                VStack(alignment: .leading, spacing: 1) {
                    if showsTime {
                        Text(verbatim: timeRange)
                            .font(.system(.body, design: .rounded, weight: .medium))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    Text(segment.title)
                        .font(.system(.body, design: .rounded, weight: .semibold))
                        .strikethrough(done, color: .secondary)
                        .foregroundStyle(done ? .secondary : .primary)
                        .lineLimit(max(1, Int((size.height - 4 - (showsTime ? line : 0)) / line)))
                        .minimumScaleFactor(0.8)
                }
                .padding(.top, 3)
                .padding(.trailing, showsStatus ? 30 : 4)
            }
            Spacer(minLength: 0)
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .overlay(alignment: .topTrailing) {
            if showsStatus, let status {
                StatusMark(status: status, color: segment.color)
                    .padding(.top, 7)
                    .padding(.trailing, 2)
                    .opacity(isPast ? 0.5 : 1)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [segment.title, timeRange, status?.label]
            .compactMap { $0 }.joined(separator: ", ")))
    }

    /// **알약.** 길이가 곧 걸리는 시간이고, 색과 그림이 곧 무엇인지다.
    private var pill: some View {
        let shape = Capsule(style: .continuous)
        let tint = segment.color
        return ZStack(alignment: .top) {
            // 알약 밑은 늘 불투명하게 막는다 — 밑으로 파고든 다리가 비쳐 알약 허리에 금이 가지 않게.
            // 지나간 일정도 알약 **색만** 흐려지고 이 바탕은 그대로다.
            shape.fill(Color(.systemBackground))
            Group {
                if segment.isFlexible {
                    // 시각이 유연한 것은 옅게 채우고 점선 — 정해진 자리가 아니라는 뜻이 모양에 있다.
                    shape.fill(tint.opacity(0.3))
                    shape.strokeBorder(tint.opacity(0.75), style: StrokeStyle(lineWidth: 1.2, dash: [3, 2.5]))
                } else {
                    shape.fill(tint.gradient)
                        .opacity(done ? 0.55 : (segment.isRoutine ? 0.85 : 1))
                }

                glyph
                    .foregroundStyle(segment.isFlexible ? tint : .white)
                    .frame(width: Self.pillWidth, height: Self.pillWidth)
            }
            // **다 지나간 일정은 알약까지 빛을 뺀다** — 맥과 같은 값. 옅게만 하면 색 알약이 그대로 또렷해
            // 지난 것과 남은 것이 한 무게로 읽혔다.
            .saturation(isPast ? 0.25 : 1)
            .opacity(isPast ? 0.45 : 1)
        }
        .frame(width: Self.pillWidth, height: max(Self.pillWidth, size.height))
        .shadow(color: segment.isFlexible ? .clear : tint.opacity(isPast ? 0.1 : 0.22), radius: 3, y: 2)
    }

    @ViewBuilder
    private var glyph: some View {
        if let symbol {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .semibold))
        } else {
            Text(verbatim: DayGlyph.letter(of: segment.title))
                .font(.system(size: 14, weight: .heavy, design: .rounded))
        }
    }

    /// "9:00–18:00 · 9시간".
    private var timeRange: String {
        "\(formatClock(segment.start))–\(formatClock(segment.end)) · \(formatHours(segment.hours))"
    }
}

// MARK: - 눌러 본 일정

/// 알약을 누르면 뜨는 카드. 무엇인지·언제인지를 다 적고, 타이머는 여기서 켠다.
/// 눌러 본 것 하나 — 시계 위 알약이든 종일 칩이든 같은 카드에 선다.
struct DetailSubject: Identifiable {
    let id: String
    let title: String
    let subtitle: String?
    let color: Color
    let symbol: String?
    let dashed: Bool
    let timeText: String
    var status: ReviewStatus?
    /// 시계 위 알약일 때만 — 타이머를 켤 수 있다.
    let segment: TimeSegment?
    /// 맥이나 이 앱에서 적어 둔 것들.
    var details: [DetailLine] = []
    /// 이 앱의 무지개 일정이면 — 여기서 고칠 수 있다.
    var event: Event? = nil
    /// 할 일로 되돌릴 수 있는 계획 블록이면 그 블록.
    var returnable: PersistentIdentifier? = nil
    /// 다른 시각으로 옮길 수 있는 계획 블록이면 그 블록과 지금 자리.
    var move: MoveTarget? = nil
}

/// 옮길 수 있는 계획 블록 하나와 지금 선 자리.
struct MoveTarget: Identifiable, Hashable {
    let id: PersistentIdentifier
    let title: String
    let start: Double
    let hours: Double
}

/// 길게 눌러 들고 끌기. **그냥 쓰는 손은 스크롤에 넘긴다.**
///
/// ⚠️ SwiftUI 의 `LongPressGesture.sequenced(before: DragGesture)` 로 되돌리지 말 것 — 들지 않고 쓸기만 해도
///    손가락을 붙들어, 블록 위에서는 화면이 넘어가지 않았다 (iOS 27 실기기에서 확인).
/// iOS 17 에는 이 다리가 없어 끌기가 없다. 카드의 '시간 바꾸기'로 옮긴다.
private struct LiftAndDrag: ViewModifier {
    let isEnabled: Bool
    let onDrag: (CGFloat) -> Void
    let onEnd: (CGFloat?) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content
                .gesture(LiftRecognizer(isEnabled: isEnabled, onDrag: onDrag, onEnd: onEnd))
                .accessibilityHint(isEnabled ? Text("길게 눌러 끌면 다른 시간으로 옮겨요") : Text(verbatim: ""))
        } else {
            content
        }
    }
}

@available(iOS 18.0, *)
private struct LiftRecognizer: UIGestureRecognizerRepresentable {
    let isEnabled: Bool
    let onDrag: (CGFloat) -> Void
    let onEnd: (CGFloat?) -> Void

    final class Coordinator { var startY: CGFloat = 0 }

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let press = UILongPressGestureRecognizer()
        press.minimumPressDuration = 0.35
        press.isEnabled = isEnabled
        return press
    }

    func updateUIGestureRecognizer(_ press: UILongPressGestureRecognizer, context: Context) {
        if press.isEnabled != isEnabled { press.isEnabled = isEnabled }
    }

    func handleUIGestureRecognizerAction(_ press: UILongPressGestureRecognizer, context: Context) {
        let y = context.converter.location(in: .global).y
        switch press.state {
        case .began:
            context.coordinator.startY = y
            onDrag(0)
        case .changed: onDrag(y - context.coordinator.startY)
        case .ended: onEnd(y - context.coordinator.startY)
        default: onEnd(nil)
        }
    }
}

/// 길게 눌러 들고 있는 블록 — 어느 알약인지와 지금 놓일 시각.
private struct MovingBlock: Equatable {
    let segmentID: String
    let title: String
    let hours: Double
    let hour: Double
}

/// 방금 한 일 — 잠깐 서는 '되돌리기'가 무엇을 무를지.
private enum PlacementUndo: Hashable {
    case placed(PersistentIdentifier)
    case moved(PersistentIdentifier, from: WeekBlocksStore.BlockPlace)
}

struct DetailLine: Identifiable {
    let icon: String
    let label: String
    let value: String
    var id: String { label }
}

private struct SegmentDetailCard: View {
    let subject: DetailSubject
    /// nil이면 단추를 안 세운다(이미 끝났거나 종일).
    let onStartTimer: (() -> Void)?
    /// 이 앱의 일정일 때만.
    let onEdit: (() -> Void)?
    /// 옮길 수 있는 계획 블록일 때만.
    let onRetime: (() -> Void)?
    /// 할 일에서 온 계획 블록일 때만.
    let onReturnToTodos: (() -> Void)?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    DayGlyph(symbol: subject.symbol, title: subject.title, color: subject.color,
                             size: 40, dashed: subject.dashed)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(subject.title)
                            .font(.title3.weight(.bold))
                            .fixedSize(horizontal: false, vertical: true)
                        if let subtitle = subject.subtitle, !subtitle.isEmpty {
                            Text(subtitle)
                                .font(.body)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Label {
                    Text(verbatim: subject.timeText)
                        .monospacedDigit()
                } icon: {
                    Image(systemName: "clock")
                }
                .font(.body)
                if let status = subject.status {
                    Text(status.label)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }

                if !subject.details.isEmpty {
                    Divider()
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(subject.details) { line in
                            HStack(alignment: .firstTextBaseline, spacing: 10) {
                                Image(systemName: line.icon)
                                    .foregroundStyle(subject.color)
                                    .frame(width: 22)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(line.label)
                                        .font(.body.weight(.semibold))
                                    Text(line.value)
                                        .font(.body)
                                        .foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                        .textSelection(.enabled)
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }

                HStack(spacing: 10) {
                    if let onEdit {
                        Button(action: onEdit) {
                            Label("수정", systemImage: "pencil")
                                .font(.body.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.bordered)
                        .tint(subject.color)
                    }
                    if let onStartTimer {
                        Button(action: onStartTimer) {
                            Label("타이머 시작", systemImage: "timer")
                                .font(.body.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(subject.color)
                    }
                }
                .padding(.top, 4)

                // 길게 눌러 끄는 것을 모르거나 손이 불편해도 여기서 시각을 고른다.
                if let onRetime {
                    Button(action: onRetime) {
                        Label("시간 바꾸기", systemImage: "clock.arrow.2.circlepath")
                            .font(.body.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.bordered)
                }

                // 말이 긴 언어가 많아 타이머 옆이 아니라 제 줄에 선다.
                if let onReturnToTodos {
                    Button(action: onReturnToTodos) {
                        Label("할 일로 되돌리기", systemImage: "arrow.uturn.backward")
                            .font(.body.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.bordered)
                }
            }
            .padding(20)
            .padding(.top, 8)
        }
    }
}

/// 블록의 시작 시각을 고르는 작은 시트 — 길게 눌러 끄는 것과 같은 일을 한다.
private struct RetimeSheet: View {
    let target: MoveTarget
    let onMove: (Double) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var start: Date

    init(target: MoveTarget, onMove: @escaping (Double) -> Void) {
        self.target = target
        self.onMove = onMove
        let midnight = Calendar.current.startOfDay(for: Date())
        _start = State(initialValue: midnight.addingTimeInterval(target.start * 3600))
    }

    /// 고른 시각(h). 5분 단위로 맞추고 하루 끝을 넘지 않게 한다.
    private var hour: Double {
        let c = Calendar.current.dateComponents([.hour, .minute], from: start)
        let raw = Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60
        return min((raw * 12).rounded() / 12, max(0, 24 - target.hours))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 8) {
                Text(target.title)
                    .font(.title3.weight(.bold))
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                DatePicker("시작 시각", selection: $start, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                Text(verbatim: "\(formatClock(hour))–\(formatClock(hour + target.hours)) · \(formatHours(target.hours))")
                    .font(.body)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 20)
            .navigationTitle("시간 바꾸기")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("취소") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("옮기기") {
                        dismiss()
                        if abs(hour - target.start) > 0.001 { onMove(hour) }
                    }
                }
            }
        }
    }
}

/// 색 동그라미 안의 흰 그림이나 첫 글자 — 알약 밖(못 들어간 일정 등)에서 무엇인지를 말한다.
private struct DayGlyph: View {
    let symbol: String?
    let title: String
    let color: Color
    var size: CGFloat = 24
    var dashed = false

    static func letter(of title: String) -> String {
        title.trimmingCharacters(in: .whitespaces).first.map { String($0).uppercased() } ?? "•"
    }

    var body: some View {
        ZStack {
            if dashed {
                Circle().fill(color.opacity(0.22))
                Circle().strokeBorder(color.opacity(0.75), style: StrokeStyle(lineWidth: 1.2, dash: [3, 2.5]))
            } else {
                Circle().fill(color.gradient)
            }
            Group {
                if let symbol {
                    Image(systemName: symbol)
                } else {
                    Text(verbatim: Self.letter(of: title))
                }
            }
            .font(.system(size: size * 0.46, weight: .heavy, design: .rounded))
            .foregroundStyle(dashed ? color : .white)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// **떡을 늘인 다리.** 위아래 끝은 알약 폭으로 퍼져 있다가 오목한 곡선으로 좁아져 목이 된다.
///
/// 곡선의 조절점을 끝 쪽에 붙여 두어 알약의 둥근 끝보다 늘 조금 바깥을 지난다 — 알약과 다리가
/// 따로 놓인 두 조각이 아니라 한 덩어리가 늘어난 것으로 읽힌다. 퍼짐이 0인 끝은 목 굵기 그대로 끝난다.
private struct GooeyBridge: Shape {
    var topFlare: CGFloat
    var bottomFlare: CGFloat
    var neck: CGFloat

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGFloat> {
        get { AnimatablePair(AnimatablePair(topFlare, bottomFlare), neck) }
        set {
            topFlare = newValue.first.first
            bottomFlare = newValue.first.second
            neck = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        let half = min(neck, rect.width) / 2
        let left = rect.midX - half, right = rect.midX + half
        let top = min(topFlare, rect.height / 2)
        let bottom = min(bottomFlare, rect.height / 2)

        var p = Path()
        // 왼쪽 — 위 끝에서 목으로
        if top > 0 {
            p.move(to: CGPoint(x: rect.minX, y: rect.minY))
            p.addCurve(to: CGPoint(x: left, y: rect.minY + top),
                       control1: CGPoint(x: rect.minX, y: rect.minY + top * 0.55),
                       control2: CGPoint(x: left, y: rect.minY + top * 0.5))
        } else {
            p.move(to: CGPoint(x: left, y: rect.minY))
        }
        // 목에서 아래 끝으로, 바닥을 건너
        p.addLine(to: CGPoint(x: left, y: rect.maxY - bottom))
        if bottom > 0 {
            p.addCurve(to: CGPoint(x: rect.minX, y: rect.maxY),
                       control1: CGPoint(x: left, y: rect.maxY - bottom * 0.5),
                       control2: CGPoint(x: rect.minX, y: rect.maxY - bottom * 0.55))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            p.addCurve(to: CGPoint(x: right, y: rect.maxY - bottom),
                       control1: CGPoint(x: rect.maxX, y: rect.maxY - bottom * 0.55),
                       control2: CGPoint(x: right, y: rect.maxY - bottom * 0.5))
        } else {
            p.addLine(to: CGPoint(x: right, y: rect.maxY))
        }
        // 오른쪽 — 목에서 위 끝으로
        p.addLine(to: CGPoint(x: right, y: rect.minY + top))
        if top > 0 {
            p.addCurve(to: CGPoint(x: rect.maxX, y: rect.minY),
                       control1: CGPoint(x: right, y: rect.minY + top * 0.5),
                       control2: CGPoint(x: rect.maxX, y: rect.minY + top * 0.55))
        } else {
            p.addLine(to: CGPoint(x: right, y: rect.minY))
        }
        p.closeSubpath()
        return p
    }
}

/// 맥에서 찍어 둔 표시 — 그 색으로 꽉 찬 동그라미에 흰 표시 (맥의 SoftCheck가 찍힌 모양).
/// 아이폰은 맥 계획표를 읽기만 하므로 누르는 단추가 아니다. 빈 동그라미도 그리지 않는다 —
/// 눌러지지 않는 빈칸은 눌러 보라는 거짓말이다.
private struct StatusMark: View {
    let status: ReviewStatus
    let color: Color
    var size: CGFloat = 22

    var body: some View {
        ZStack {
            Circle().fill(tint)
            Image(systemName: symbol)
                .font(.system(size: size * 0.45, weight: .black))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .shadow(color: tint.opacity(0.35), radius: 3, y: 1.5)
        .accessibilityHidden(true)
    }

    private var symbol: String {
        switch status {
        case .partial: "circle.lefthalf.filled"
        case .skipped: "xmark"
        case .done: "checkmark"
        }
    }

    private var tint: Color {
        switch status {
        case .partial: .yellow
        case .skipped: .red.opacity(0.85)
        case .done: color
        }
    }
}

// MARK: - 글자 (파일 안에서만)

/// 7.5 → "7:30".
fileprivate func formatClock(_ hour: Double) -> String {
    let clamped = max(0, min(24, hour))
    let h = Int(clamped)
    let m = Int(((clamped - Double(h)) * 60).rounded())
    if m == 60 { return String(format: "%d:00", min(24, h + 1)) }
    return String(format: "%d:%02d", h, m)
}

/// 1.5 → "1시간 30분".
fileprivate func formatHours(_ hours: Double) -> String {
    let total = Int((hours * 60).rounded())
    let h = total / 60
    let m = total % 60
    if h == 0 { return String(localized: "\(m)분") }
    if m == 0 { return String(localized: "\(h)시간") }
    return String(localized: "\(h)시간 \(m)분")
}

// MARK: - 하루 탭

/// 무지개와 따로 선 '하루' 탭. 오늘에서 시작해 전날·다음 날로 넘긴다.
/// 무지개에서 날짜를 누르면 그 날을 연 채로 이 탭으로 넘어온다 (→ openDayTabRequested).
/// 날이 바뀌면 화면을 통째로 새로 세운다 — 하루 화면은 처음 설 때 한 번 읽고 그린다.
struct DayTab: View {
    @Bindable var viewModel: ScheduleViewModel
    /// 앱이 들고 있는다 — 무지개에서 날짜를 누르면 앱이 이 값을 그 날로 바꾸고 이 탭을 연다.
    @Binding var date: Date
    /// 할 일을 끌어다 놓을 수 있는가 (→ TodayModesView).
    var acceptsTodoDrops: Bool = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        DayTimeAnalysisView(date: date, viewModel: viewModel, onStep: { step in
            let cal = Calendar.current
            date = step == 0
                ? cal.startOfDay(for: Date())
                : cal.date(byAdding: .day, value: step, to: date) ?? date
        }, acceptsTodoDrops: acceptsTodoDrops)
        .id(date)
        // 자정을 넘겨 다시 열었으면 어제를 보고 있게 된다 — 돌아올 때 하루가 지났으면 오늘로.
        .onChange(of: scenePhase) { old, phase in
            guard phase == .active, old == .background else { return }
            let today = Calendar.current.startOfDay(for: Date())
            if date < today { date = today }
        }
    }
}

/// 타임라인에 할 일을 끌어 놓는 받이. 끄는 동안 놓일 시각을 알리고, 놓으면 그 시각에 세운다.
/// `dropDestination`은 끄는 자리를 알려 주지 않아 선을 따라 세울 수 없다 — 그래서 DropDelegate.
private struct TodoTimeDrop: DropDelegate {
    let enabled: Bool
    let hourAt: (CGFloat) -> Double
    let hover: (Double?) -> Void
    let place: (String, Double) -> Void

    func validateDrop(info: DropInfo) -> Bool { enabled && info.hasItemsConforming(to: [.plainText]) }
    func dropEntered(info: DropInfo) { hover(hourAt(info.location.y)) }
    func dropUpdated(info: DropInfo) -> DropProposal? {
        hover(hourAt(info.location.y))
        return DropProposal(operation: .copy)
    }
    func dropExited(info: DropInfo) { hover(nil) }

    func performDrop(info: DropInfo) -> Bool {
        let hour = hourAt(info.location.y)
        guard let provider = info.itemProviders(for: [.plainText]).first else { hover(nil); return false }
        _ = provider.loadObject(ofClass: NSString.self) { object, _ in
            guard let token = object as? String else { return }
            DispatchQueue.main.async { place(token, hour) }
        }
        return true
    }
}
