//
//  TodayModesView.swift
//  ScheduleDensityApp
//
//  **오늘 — 목록과 타임라인 두 모드.** 맥 '오늘' 화면(하루 + 할 일 두 판)을 아이폰 폭에 맞춘 것.
//
//  목록 모드는 할 일 화면 그대로다 — 오늘 할 일과 아직 정하지 않은 일을 넓은 줄로 보고 정한다.
//  타임라인 모드로 넘어가면 그 할 일들이 아래로 모이며 **가로 한 줄**로 줄어든다.
//  하루 타임라인이 화면 폭을 다 쓰고, 알약은 길게 눌러 위로 끌어다 놓는다. 목록으로 돌아가면 다시 펴진다.
//
//  ⚠️ 옆으로 나누지 않는다. 한때 오른쪽에 84pt 기둥으로 세웠더니 제목이 서너 글자에서 잘리고
//     타임라인도 그만큼 좁아졌다 — 폰의 폭은 둘이 나눠 가질 만큼 넓지 않다 (사용자 의견, 2026-12-23).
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
    /// 할 일이 목록처럼 펴져 있는가 — 목록에서 넘어올 때 펴진 채로 시작해 아래 한 줄로 줄어든다.
    @State private var railWide = true
    @State private var dayDate = Calendar.current.startOfDay(for: Date())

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
                    VStack(spacing: 0) {
                        DayTab(viewModel: schedule, date: $dayDate, acceptsTodoDrops: true)
                            .opacity(railWide ? 0 : 1)
                            .allowsHitTesting(!railWide)
                        TodoRail(wide: railWide)
                            .frame(height: railWide ? geo.size.height : nil)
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

// MARK: - 놓을 할 일들

/// 아직 오늘 시각을 안 정한 할 일들. 펴지면 목록 줄, 줄어들면 옆으로 넘기는 알약 한 줄이다.
/// 오늘 이미 타임라인에 놓은 일은 빠진다 — 놓는 순간 줄에서 내려가 타임라인 카드로만 선다.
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
        let layout = wide
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 10))
        ScrollView(wide ? .vertical : .horizontal) {
            layout {
                ForEach(items) { item in
                    RailChip(item: item, tint: tint(of: item), wide: wide)
                }
            }
            .padding(.horizontal, 16)
            // 다 놓았으면 빈 줄을 남기지 않는다.
            .padding(.vertical, wide || !items.isEmpty ? 12 : 0)
            .frame(maxWidth: wide ? .infinity : nil, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .fixedSize(horizontal: false, vertical: !wide)
        .background(alignment: .top) {
            // 줄었을 때만 타임라인과 가르는 가는 선.
            Rectangle()
                .fill(Color.primary.opacity(wide || items.isEmpty ? 0 : 0.08))
                .frame(height: 1)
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

/// 할 일 하나 — 펴지면 목록 줄, 줄어들면 제 글자만큼의 알약. 같은 뷰가 모양만 바꿔서 줄이 알약으로 줄어든다.
private struct RailChip: View {
    let item: BacklogItem
    let tint: Color
    let wide: Bool

    var body: some View {
        HStack(spacing: wide ? 12 : 8) {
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
                .layoutPriority(wide ? 0 : -1)
            // 시간을 안 정한 일은 '0분'이라고 거짓말하지 않는다 — 비워 둔다.
            if item.durationHours > 0 {
                Text(formatDuration(item.durationHours))
                    .font(.body)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.horizontal, wide ? 14 : 16)
        .padding(.vertical, 12)
        // 아주 긴 제목 하나가 줄을 다 차지하지 않게 — 옆에 더 있다는 것이 보여야 넘겨 본다.
        .frame(maxWidth: wide ? .infinity : 240, minHeight: wide ? 52 : 48)
        .fixedSize(horizontal: !wide, vertical: false)
        .background(tint.opacity(0.14), in: RoundedRectangle(cornerRadius: wide ? 16 : 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: wide ? 16 : 24, style: .continuous)
            .strokeBorder(tint.opacity(0.35), lineWidth: 1))
        .contentShape(RoundedRectangle(cornerRadius: wide ? 16 : 24, style: .continuous))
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
