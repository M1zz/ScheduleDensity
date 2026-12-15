//
//  TodayModesView.swift
//  ScheduleDensityApp
//
//  **오늘 — 목록과 타임라인 두 모드.** 맥 '오늘' 화면(하루 + 할 일 두 판)을 아이폰 폭에 맞춘 것.
//
//  목록 모드는 할 일 화면 그대로다 — 오늘 할 일과 아직 정하지 않은 일을 넓은 줄로 보고 정한다.
//  타임라인 모드로 넘어가면 그 할 일들이 오른쪽으로 모이며 **좁은 알약**으로 줄어든다.
//  하루 타임라인이 화면 대부분을 차지하고, 알약은 길게 눌러 끌어다 놓을 손잡이만 남는다.
//  글씨는 잘려도 된다 — 여기서는 놓기만 한다. 목록으로 돌아가면 다시 넓어진다 (사용자 의견, 2026-12-14).
//
//  ⚠️ 시스템 TabView 를 쓰지 않는다. 탭을 바꾸면 화면을 통째로 갈아 끼워서
//     줄이 알약으로 줄어드는 연결이 탭 사이를 건너가지 못한다. 한 화면 안의 두 모드다.
//

import SwiftUI
import SwiftData

enum TodayMode: String {
    case list, timeline
}

struct TodayModesView<ListContent: View>: View {
    @Bindable var schedule: ScheduleViewModel
    @ViewBuilder let list: () -> ListContent

    @AppStorage("todayMode") private var modeRaw = TodayMode.list.rawValue
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// 타임라인이 서 있는가. 목록으로 돌아갈 때는 알약이 다 펴진 다음에 내린다.
    @State private var showsTimeline = false
    /// 알약 기둥이 펴져 있는가 — 목록에서 넘어올 때 넓은 줄로 시작해 좁아진다.
    @State private var railWide = true
    @State private var dayDate = Calendar.current.startOfDay(for: Date())

    /// 알약 기둥의 폭. 손가락으로 잡기 좋은 알약(72) + 여백.
    static var railWidth: CGFloat { 84 }

    private var mode: TodayMode { TodayMode(rawValue: modeRaw) ?? .list }
    private var morph: Animation? { reduceMotion ? nil : .spring(response: 0.42, dampingFraction: 0.86) }

    var body: some View {
        ZStack {
            list()
                .opacity(showsTimeline ? 0 : 1)
                .allowsHitTesting(!showsTimeline)
                .accessibilityHidden(showsTimeline)

            if showsTimeline {
                GeometryReader { geo in
                    HStack(spacing: 0) {
                        DayTab(viewModel: schedule, date: $dayDate, acceptsTodoDrops: true)
                            .opacity(railWide ? 0 : 1)
                            .allowsHitTesting(!railWide)
                        TodoRail(wide: railWide)
                            .frame(width: railWide ? geo.size.width : Self.railWidth)
                    }
                }
                .transition(.opacity)
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { modeBar }
        .onAppear {
            if mode == .timeline {
                showsTimeline = true
                railWide = false
            }
        }
    }

    // MARK: 전환

    private func switchTo(_ next: TodayMode) {
        guard next != mode else { return }
        modeRaw = next.rawValue
        UISelectionFeedbackGenerator().selectionChanged()
        switch next {
        case .timeline:
            // 넓은 줄로 먼저 선 다음 한 박자 뒤에 좁아진다 — 목록이 알약으로 줄어드는 것처럼 보이게.
            railWide = true
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) { showsTimeline = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0 : 0.12)) {
                withAnimation(morph) { railWide = false }
            }
        case .list:
            withAnimation(morph) { railWide = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0 : 0.3)) {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { showsTimeline = false }
            }
        }
    }

    /// 탭바처럼 생긴 두 칸 — 할 일 · 타임라인.
    private var modeBar: some View {
        HStack(spacing: 4) {
            modeButton(.list, title: "할 일", symbol: "checklist")
            modeButton(.timeline, title: "타임라인", symbol: "clock")
        }
        .padding(4)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(Color.primary.opacity(0.06), lineWidth: 1))
        .shadow(color: .black.opacity(0.08), radius: 10, y: 3)
        .padding(.top, 6)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity)
    }

    private func modeButton(_ target: TodayMode, title: LocalizedStringKey, symbol: String) -> some View {
        let selected = mode == target
        return Button { switchTo(target) } label: {
            Label(title, systemImage: symbol)
                .font(.body.weight(selected ? .semibold : .regular))
                // 글씨는 늘 기본색, 고른 칸은 굵게 + 옅은 바탕. 옅은 파랑 · 회색 글씨, 꽉 찬 파랑 바탕은
                // 손쉬운 사용 대비 점검에 걸렸다 (꽉 찬 파랑은 둥근 모서리 밖 바탕까지 재는 듯하다).
                .foregroundStyle(Color.primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(selected ? Color.primary.opacity(0.1) : .clear, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

// MARK: - 알약 기둥

/// 아직 오늘 시각을 안 정한 할 일들. 넓으면 목록 줄, 좁으면 끌어 놓을 알약이다.
/// 오늘 이미 타임라인에 놓은 일은 빠진다 — 놓는 순간 기둥에서 내려가 타임라인 카드로만 선다.
private struct TodoRail: View {
    let wide: Bool

    @Query(sort: [SortDescriptor(\BacklogItem.sortIndex), SortDescriptor(\BacklogItem.createdAt)])
    private var allItems: [BacklogItem]
    @Query private var categories: [BacklogCategory]

    @State private var assigned: Set<String> = []
    @State private var periods: [String: (start: Date, end: Date)] = [:]

    /// 급한 것부터 (→ TodoWhen). 같으면 원래 순서.
    private var items: [BacklogItem] {
        allItems
            .filter { TodoSharing.isVisible($0) && !$0.isCompleted && $0.parentToken == nil
                && !assigned.contains($0.title) }
            .enumerated()
            .sorted { l, r in
                let a = TodoWhen.of(periods[l.element.dragToken]).rawValue
                let b = TodoWhen.of(periods[r.element.dragToken]).rawValue
                return a != b ? a < b : l.offset < r.offset
            }
            .map(\.element)
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: wide ? .leading : .center, spacing: 8) {
                ForEach(items) { item in
                    RailChip(item: item, tint: tint(of: item), wide: wide)
                }
            }
            .padding(.horizontal, wide ? 16 : 6)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: wide ? .leading : .center)
        }
        .scrollIndicators(.hidden)
        .background(alignment: .leading) {
            // 좁을 때만 타임라인과 가르는 가는 선.
            Rectangle()
                .fill(Color.primary.opacity(wide ? 0 : 0.06))
                .frame(width: 1)
        }
        .background(Color(.systemBackground).opacity(wide ? 1 : 0))
        .onAppear(perform: refresh)
        .onReceive(NotificationCenter.default.publisher(for: .weekBlocksPlanDidChange)) { _ in
            withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) { refresh() }
        }
    }

    private func refresh() {
        assigned = WeekBlocksStore.shared.titlesAssigned(to: Date())
        periods = TodoEventBridge.shared.periodsByToken()
    }

    private func tint(of item: BacklogItem) -> Color {
        guard let id = item.categoryID,
              let category = categories.first(where: { $0.uuid == id })
        else { return .accentColor }
        return paletteColor(category.colorName)
    }
}

/// 할 일 하나 — 넓으면 목록 줄, 좁으면 72pt 알약. 같은 뷰가 모양만 바꿔서 줄이 알약으로 줄어든다.
private struct RailChip: View {
    let item: BacklogItem
    let tint: Color
    let wide: Bool

    var body: some View {
        let layout = wide
            ? AnyLayout(HStackLayout(alignment: .center, spacing: 12))
            : AnyLayout(VStackLayout(alignment: .center, spacing: 2))
        layout {
            if wide {
                Circle()
                    .strokeBorder(tint, lineWidth: 2)
                    .frame(width: 22, height: 22)
                    .transition(.opacity)
            }
            Text(item.title)
                .font(.body.weight(.semibold))
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: wide ? .infinity : nil, alignment: .leading)
            // 시간을 안 정한 일은 '0분'이라고 거짓말하지 않는다 — 비워 둔다.
            if item.durationHours > 0 {
                Text(shortDuration(item.durationHours))
                    .font(.body)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, wide ? 14 : 6)
        .padding(.vertical, wide ? 12 : 8)
        .frame(width: wide ? nil : 72)
        .frame(maxWidth: wide ? .infinity : nil, minHeight: wide ? 52 : 60)
        .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: wide ? 16 : 30, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: wide ? 16 : 30, style: .continuous)
            .strokeBorder(tint.opacity(0.35), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: wide ? 16 : 30, style: .continuous))
        // 길게 눌러 들어 타임라인에 놓는다 (→ DayTimeAnalysisView 의 TodoTimeDrop).
        .draggable(item.dragToken) {
            let _ = TodoDragSession.began(title: item.title, hours: item.durationHours)
            Text(item.title)
                .font(.body.weight(.semibold))
                .lineLimit(1)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(tint.opacity(0.25), in: Capsule())
        }
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text("길게 눌러 타임라인에 끌어다 놓기"))
    }

    /// 좁은 알약에 들어갈 길이 — '1시간 30분' 대신 '1.5시간', 한 시간이 안 되면 '30분'.
    private func shortDuration(_ hours: Double) -> String {
        if !wide {
            if hours < 1 { return String(localized: "\(Int((hours * 60).rounded()))분") }
            let whole = hours.rounded() == hours
            return whole ? String(localized: "\(Int(hours))시간")
                         : String(localized: "\(hours.formatted(.number.precision(.fractionLength(1))))시간")
        }
        return formatDuration(hours)
    }
}


/// **지금 들고 있는 할 일.** 들어 올리는 순간(손에 들 그림을 그릴 때) 적어 둔다.
///
/// 아이폰은 놓기 전에는 끌고 온 내용을 읽게 해 주지 않는다. 타임라인이 놓일 블록을
/// **그 길이 그대로** 미리 그리려면 무엇을 들었는지 따로 알아야 한다.
@MainActor
enum TodoDragSession {
    private(set) static var title: String?
    /// 시간표에 설 길이 — 놓을 때의 셈과 같다 (→ WeekBlocksStore.placeTodo).
    private(set) static var hours: Double = 1

    static func began(title: String, hours: Double) {
        self.title = title
        self.hours = hours > 0 ? max(0.25, hours) : 1
    }
}
