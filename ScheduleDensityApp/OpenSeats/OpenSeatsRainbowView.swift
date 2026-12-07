//
//  OpenSeatsRainbowView.swift
//  ScheduleDensityApp
//
//  새 디자인의 무지개 화면: "무지개는 빈자리에 뜬다".
//  설정 ▸ 앞으로 만들 기능 ▸ 새 디자인(`design.new`)을 켰을 때만 보인다.
//  꺼져 있으면 지금 화면(ContentView ▸ TimelineDensityView)이 그대로다.
//
//  지금 화면의 기능은 없애지 않는다. 긴 무지개(빈칸을 길게 눌러 긋기, 날짜별 목록, 처음 안내)는
//  아래 '전체 일정' 줄로 그대로 열린다.
//

import SwiftUI
import SwiftData

/// 시트에 넘길 날짜 하나.
struct SeatDayPick: Identifiable {
    let date: Date
    var id: Date { date }
}

struct OpenSeatsRainbowView: View {
    @Bindable var viewModel: ScheduleViewModel
    /// 날짜(왼쪽 요일)를 누르면 그 날의 하루 화면을 연다.
    var onOpenDay: (Date) -> Void = { _ in }

    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    @State private var board = SeatBoard.empty
    @State private var events: [String: Event] = [:]
    @State private var showingSettings = false
    @State private var showingFull = false
    @State private var addOn: SeatDayPick?
    /// 누른 기둥의 일정 (시트로 보인다).
    @State private var eventToView: Event?
    @State private var pendingEditEvent: Event?
    @State private var pendingSplitEvent: Event?
    @State private var todoToSplit: BacklogItem?
    /// '그날에 무엇을 할까'를 열 날.
    @State private var planDay: SeatDayPick?
    @AppStorage(MacCompanion.usesMacKey) private var usesMac = false
    @AppStorage(MacCompanion.seenKey) private var seenMacCompanion = false

    private var today: Date { Calendar.current.startOfDay(for: Date()) }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    SeatGridView(board: board,
                                 title: { events[$0]?.title },
                                 onEvent: { eventToView = events[$0] },
                                 onOpenSeat: { planDay = SeatDayPick(date: $0.date) },
                                 onLongPressOpenSeat: { addOn = SeatDayPick(date: $0.date) },
                                 onDay: { onOpenDay($0.date) })
                    SeatLegend()
                    fullLink
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 24)
            }
            .background(Seat.bg.ignoresSafeArea())
            // 아래 단추 하나. 탭바 위 안전 영역 안에 선다.
            .safeAreaInset(edge: .bottom, spacing: 0) { planButton }
            .sheet(item: $planDay, onDismiss: refreshSoon) { pick in
                SeatPlanView(viewModel: viewModel, initialDay: pick.date)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbar }
            .navigationDestination(isPresented: $showingFull) {
                TimelineDensityView(viewModel: viewModel)
                    .navigationTitle("일정 밀도")
                    .navigationBarTitleDisplayMode(.inline)
            }
            .sheet(isPresented: $viewModel.showingAddEvent, onDismiss: refreshSoon) {
                AddEventView(viewModel: viewModel, eventToEdit: viewModel.eventToEdit)
            }
            .sheet(item: $addOn, onDismiss: refreshSoon) { pick in
                AddEventView(viewModel: viewModel, initialStartDate: pick.date, initialEndDate: pick.date)
            }
            // 시트가 다 닫힌 뒤에 다음 화면을 연다 (겹치면 두 번째가 안 뜬다).
            .sheet(item: $eventToView, onDismiss: afterEventSheet) { event in
                SeatEventSheet(event: event, viewModel: viewModel) {
                    pendingEditEvent = event
                    eventToView = nil
                } onSplit: {
                    pendingSplitEvent = event
                    eventToView = nil
                } onOpenTodos: {
                    eventToView = nil
                    NotificationCenter.default.post(name: .openTodoTabRequested, object: nil)
                }
            }
            .sheet(item: $todoToSplit, onDismiss: refreshSoon) { item in
                if let container = TodoEventBridge.shared.todoContainer {
                    NavigationStack { TodoDetailView(root: item) }
                        .modelContainer(container)
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView(viewModel: viewModel)
            }
            .task {
                viewModel.setModelContext(modelContext)
                refresh()
                #if DEBUG
                await openDemoScreen()
                #endif
            }
            .onChange(of: viewModel.dataRefreshTrigger) { _, _ in refresh() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active { refresh() }
            }
        }
    }

    // MARK: 머리말

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let first = board.days.first {
                Text(first.slackHours > 0
                     ? String(localized: "오늘은 \(Seat.hours(first.slackHours)) 비어요")
                     : String(localized: "오늘은 빈 시간이 없어요"))
                    .font(.subheadline)
                    .foregroundStyle(Seat.sub)
            }
            if let freest = board.freestDay {
                Text(board.days.allSatisfy { $0.claims == 0 }
                     ? String(localized: "앞으로 7일은 비어 있어요.")
                     : freest.date == today
                        ? String(localized: "오늘이 가장 한가해요")
                        : String(localized: "\(Seat.weekday(freest.date))이 가장 한가해요"))
                    .font(.title.weight(.heavy))
                    .foregroundStyle(Seat.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("붙잡는 일 \(freest.claims)개 · 빈 시간 \(freest.slackHours > 0 ? Seat.hours(freest.slackHours) : String(localized: "없음"))")
                    .font(.subheadline)
                    .foregroundStyle(Seat.sub)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// 가장 한가한 날에 무엇을 할지 정하러 간다.
    @ViewBuilder
    private var planButton: some View {
        if let freest = board.freestDay {
            Button {
                planDay = SeatDayPick(date: freest.date)
            } label: {
                HStack(spacing: 6) {
                    Text("\(freest.date == today ? String(localized: "오늘") : Seat.weekday(freest.date))에 무엇을 할까요?")
                    Image(systemName: "chevron.forward").font(.subheadline.weight(.bold))
                }
            }
            .buttonStyle(SeatPrimaryButtonStyle())
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Seat.bg)
        }
    }

    /// 긴 무지개(지금 화면)로 가는 줄. 빈칸을 길게 눌러 긋기와 날짜별 목록이 거기 있다.
    private var fullLink: some View {
        Button { showingFull = true } label: {
            HStack {
                Text("전체 일정")
                Spacer()
                Image(systemName: "chevron.forward").font(.footnote.weight(.semibold))
            }
            .font(.subheadline)
            .foregroundStyle(Seat.ink)
            .padding(.vertical, 12)
            .overlay(alignment: .top) { Seat.line.frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem(placement: .topBarLeading) {
            Text("오늘부터 7일")
                .font(.footnote.monospaced())
                .foregroundStyle(Seat.sub)
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button { showingSettings = true } label: {
                Image(systemName: "gearshape")
                    .overlay(alignment: .topTrailing) {
                        if !usesMac && !seenMacCompanion {
                            Circle().fill(Seat.open(0)).frame(width: 8, height: 8).offset(x: 3, y: -2)
                        }
                    }
            }
            .accessibilityLabel(!usesMac && !seenMacCompanion ? Text("설정, 새로 볼 것 있음") : Text("설정"))
            .accessibilityInputLabels([Text("설정")])
            Button {
                viewModel.eventToEdit = nil
                viewModel.showingAddEvent = true
            } label: {
                Image(systemName: "plus")
            }
            .accessibilityLabel("일정 추가")
        }
    }

    // MARK: 읽기

    private func refresh() {
        let result = viewModel.seatBoard()
        board = result.board
        events = result.events
    }

    #if DEBUG
    /// 스크린샷용: 실행 인자로 고른 화면을 연 채로 뜬다 (→ SeatDemo).
    private func openDemoScreen() async {
        guard SeatDemo.isOn, let open = SeatDemo.open else { return }
        try? await Task.sleep(for: .milliseconds(900))
        refresh()
        switch open {
        case "event":
            eventToView = events.values.filter { $0.seatSource == .own && $0.startDate != $0.endDate }
                .sorted { $0.title < $1.title }.first
        case "plan":
            if let freest = board.freestDay { planDay = SeatDayPick(date: freest.date) }
        case "add":
            // 빈 시간이 모자란 날
            if let tight = board.days.first(where: { $0.slackHours < 2 }) ?? board.days.first { addOn = SeatDayPick(date: tight.date) }
        case "addFull":
            // 일곱 자리가 다 찬 날
            if let full = board.days.first(where: { $0.openSeats == 0 }) ?? board.days.last { addOn = SeatDayPick(date: full.date) }
        default: break
        }
    }
    #endif

    private func afterEventSheet() {
        if let event = pendingEditEvent {
            pendingEditEvent = nil
            viewModel.eventToEdit = event
            viewModel.showingAddEvent = true
        } else if let event = pendingSplitEvent {
            pendingSplitEvent = nil
            todoToSplit = TodoEventBridge.shared.makeTodo(for: event)
        } else {
            refresh()
        }
    }

    /// 시트가 닫히며 저장이 끝난 뒤에 다시 읽는다.
    private func refreshSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { refresh() }
    }
}
