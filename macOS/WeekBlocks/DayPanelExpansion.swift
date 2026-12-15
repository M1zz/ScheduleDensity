//
//  DayPanelExpansion.swift
//  무지개 공방
//
//  일간의 판 하나를 크게 편다.
//
//  오늘의 계획은 오른쪽 위 반쪽에 있어 줄이 길어지면 답답했다. 판을 누르면 그 판이 화면을 다 차지하도록
//  좍 늘어나고, 나머지 판은 비켜선다. 접는 길은 다섯 — 펴진 판 바탕을 다시 누르기, 오른쪽 위 접기 단추,
//  위쪽 손잡이를 아래로 끌기, 판 밖(요일 줄·안내)을 누르기, Esc.
//
//  판 안의 단추·체크·알약은 그대로 먼저 눌린다. 판을 펴는 탭은 그 아래 빈 바탕이 받는다.
//

import SwiftUI

/// 일간에서 크게 펼 수 있는 판.
enum DayPanel: Hashable {
    case schedule, plan, backlog
}

extension AnyTransition {
    /// 비켜서는 판 — 작아지며 옅어진다. 크게 펴는 판이 그 자리를 채우며 늘어난다.
    static let panelAside = AnyTransition.scale(scale: 0.9, anchor: .center).combined(with: .opacity)
}

extension Animation {
    /// 판을 펴고 접는 결. 목표를 조금 지나쳤다가 돌아온다 — 툭 멈추면 딱딱하다.
    static let panelSpring = Animation.spring(response: 0.48, dampingFraction: 0.66)
}

/// 판이 출렁이는 정도. 가로와 세로가 엇갈려 움직여야 '쫀득'하게 읽힌다 —
/// 가로로 늘어나는 동안 세로는 살짝 눌렸다가, 자리를 잡으며 반대로 한 번 튕긴다.
private struct Jelly {
    var x: CGFloat = 1
    var y: CGFloat = 1
}

private struct ExpandablePanel: ViewModifier {
    let panel: DayPanel
    @Binding var expanded: DayPanel?

    /// 손잡이를 끌어 내린 만큼. 넘으면 접는다.
    @State private var pull: CGFloat = 0
    /// 움직임 줄이기를 켠 사람에게는 출렁이지 않는다.
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isExpanded: Bool { expanded == panel }

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            // 판 바탕을 누르면 편다. 펴진 판의 바탕을 다시 누르면 접는다 — 같은 자리, 같은 손짓으로 오간다.
            // 판 안의 단추·체크·알약은 그대로 먼저 눌린다.
            .onTapGesture {
                if isExpanded {
                    collapse()
                } else if expanded == nil {
                    Haptic.tick()
                    withAnimation(.panelSpring) { expanded = panel }
                }
            }
            .overlay(alignment: .top) {
                if isExpanded {
                    handle
                        .transition(.opacity)
                }
            }
            .overlay(alignment: .topTrailing) {
                if isExpanded {
                    Button {
                        collapse()
                    } label: {
                        Label("접기", systemImage: "arrow.down.right.and.arrow.up.left")
                            .labelStyle(.iconOnly)
                            .font(.body.weight(.semibold))
                            .frame(width: 28, height: 28)
                            .floatingBackdrop(in: Circle())
                    }
                    .buttonStyle(.squish)
                    .help("접기 (Esc)")
                    .padding(10)
                    .transition(.pop)
                }
            }
            // 펴고 접힐 때 한 번 출렁인다 — 커졌다(약 108%) 살짝 줄었다 제자리로.
            .keyframeAnimator(initialValue: Jelly(), trigger: reduceMotion ? false : isExpanded) { view, j in
                view.scaleEffect(x: j.x, y: j.y, anchor: .top)
            } keyframes: { _ in
                KeyframeTrack(\.x) {
                    CubicKeyframe(1.08, duration: 0.16)
                    SpringKeyframe(0.97, duration: 0.18, spring: .snappy)
                    SpringKeyframe(1.0, duration: 0.32, spring: .bouncy)
                }
                KeyframeTrack(\.y) {
                    CubicKeyframe(0.96, duration: 0.12)
                    SpringKeyframe(1.05, duration: 0.2, spring: .snappy)
                    SpringKeyframe(1.0, duration: 0.34, spring: .bouncy)
                }
            }
            // 끌어 내리는 동안 판이 손을 따라 조금 내려가고 작아진다 — 놓으면 접힌다는 것이 미리 보인다.
            .offset(y: pull * 0.5)
            .scaleEffect(1 - min(pull, 160) / 1600, anchor: .top)
    }

    /// 위쪽 가운데 손잡이. 아래로 끌면 접는다.
    private var handle: some View {
        Capsule()
            .fill(Color.secondary.opacity(0.45))
            .frame(width: 44, height: 5)
            .padding(.vertical, 6)
            .padding(.horizontal, 30)
            .contentShape(Rectangle())
            .hoverCursor(.resizeUpDown)
            .gesture(
                DragGesture(minimumDistance: 3)
                    .onChanged { v in pull = max(0, v.translation.height) }
                    .onEnded { v in
                        if v.translation.height > 60 || v.predictedEndTranslation.height > 140 {
                            collapse()
                        } else {
                            withAnimation(Motion.squish) { pull = 0 }
                        }
                    }
            )
            .help("아래로 끌어 접기")
    }

    private func collapse() {
        Haptic.tick()
        withAnimation(.panelSpring) {
            expanded = nil
            pull = 0
        }
    }
}

extension View {
    /// 누르면 크게 펴지는 일간의 판 (→ ExpandablePanel).
    func expandable(_ panel: DayPanel, expanded: Binding<DayPanel?>) -> some View {
        modifier(ExpandablePanel(panel: panel, expanded: expanded))
    }
}

/// **일간의 두 칸 — 키는 왼쪽 타임라인이 정한다.**
///
/// 예전에는 두 칸의 키를 긴 쪽에 맞췄다. 할 일이 늘면 오른쪽이 길어지고, 타임라인 판이 따라 늘어나
/// 아래가 하얗게 비었다. 이제 오른쪽은 타임라인 높이를 받고, 넘치는 할 일은 판 안에서 스크롤한다
/// (→ BacklogSection.scrollsContent). 타임라인이 아주 짧은 날에도 오른쪽이 찌그러지지 않게 바닥 키를 둔다.
/// 판 하나를 크게 펴서 칸이 하나뿐이면 그 칸이 폭을 다 쓰고 제 키대로 선다.
struct DayColumnsLayout: Layout {
    var spacing: CGFloat = 14
    /// 오른쪽 칸(오늘의 계획 + 할 일)의 바닥 키.
    var minTrailingHeight: CGFloat = 420

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let first = subviews.first else { return .zero }
        if subviews.count == 1 {
            let size = first.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
            return CGSize(width: proposal.width ?? size.width, height: size.height)
        }
        let width = proposal.width ?? (first.sizeThatFits(.unspecified).width * 2 + spacing)
        let column = (width - spacing) / 2
        let leading = first.sizeThatFits(ProposedViewSize(width: column, height: nil)).height
        return CGSize(width: width, height: max(leading, minTrailingHeight))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        if subviews.count == 1 {
            subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
            return
        }
        let column = (bounds.width - spacing) / 2
        for (i, subview) in subviews.prefix(2).enumerated() {
            let x = bounds.minX + CGFloat(i) * (column + spacing)
            subview.place(at: CGPoint(x: x, y: bounds.minY),
                          proposal: ProposedViewSize(width: column, height: bounds.height))
        }
    }
}


// MARK: - 오늘 하루 ↔ 한 주
//
// **하루가 한 주로 주욱 늘어나고, 한 주는 하루로 오므라든다.**
//
// '계획 보기'를 켜면 화면을 갈아 끼우지 않는다. 보던 하루가 양옆으로 주욱 늘어나 창을 채우고,
// 한 주는 그 하루 자리에 오므라든 모양에서 제 폭으로 펼쳐지며 나타난다.
// 닫을 때는 거꾸로 — 한 주가 하루 자리로 오므라들고, 하루는 넓게 퍼진 모양에서 제 폭으로 모인다.
// 두 판 모두 이미 선 그림을 늘이고 줄이기만 한다 — 시간표를 다시 놓지 않아 끊기지 않는다.

enum DayWeekExpansion {
    /// 두 판이 저마다 '지금' 줄의 높이를 재는 좌표 (→ NowLineReport).
    static let space = "dayWeek.board"

    /// 두 판의 '지금' 줄이 판 안 어디에 섰는지. 하루는 같은 시각 높이(→ DayScheduleView.hourHeight)라,
    /// 이 둘만 맞추면 모든 일정이 세로로도 제자리에 겹친다.
    /// 스크롤할 때마다 바뀌는 값이라 화면을 다시 그리지 않는 상자에 둔다 — 펼치는 순간에만 읽는다.
    final class Alignment {
        var dayNowY: CGFloat?
        var weekNowY: CGFloat?
        /// 하루의 '지금' 줄에서 한 주의 '지금' 줄까지. 어느 쪽이든 아직 못 쟀으면 0.
        var dayToWeek: CGFloat {
            guard let dayNowY, let weekNowY else { return 0 }
            return weekNowY - dayNowY
        }
    }

    /// 펼침의 결.
    static let animation = Animation.spring(response: 0.5, dampingFraction: 0.9)

    /// 오늘 하루 — 계획을 열면 창 폭으로 늘어나며 흐려진다.
    static func today(sides: Bool, lift: CGFloat) -> AnyTransition {
        .modifier(active: Zoom(amount: 1, sides: sides, isWeek: false, lift: lift),
                  identity: Zoom(amount: 0, sides: sides, isWeek: false, lift: lift))
    }

    /// 하루 판의 시간표가 서는 가로 자리 (→ ContentView.todayBoard: 하루만이면 720, 할 일 판(400 + 사이 14)과 함께면 1100, 가운데).
    static func dayRect(in width: CGFloat, sides: Bool) -> (x: CGFloat, w: CGFloat) {
        let board = min(width, sides ? 1100 : 720)
        return ((width - board) / 2, max(1, board - (sides ? sideWidth(board: board) + sideSpacing : 0)))
    }

    /// 하루 옆 할 일 판의 폭 — 판의 반. 좁은 창에서도 400 아래로는 줄이지 않고, 600 을 넘기지 않는다.
    /// 400 으로 못 박아 두었더니 창을 넓혀도 시간표만 커지고 할 일은 작게 남았다 (사용자 의견, 2026-12-16).
    static func sideWidth(board: CGFloat) -> CGFloat {
        min(600, max(400, ((board - sideSpacing) / 2).rounded()))
    }

    /// 하루와 할 일 판 사이.
    static let sideSpacing: CGFloat = 14

    /// **하루와 한 주가 나눠 쓰는 판 바탕 하나.** 하루 시간표 자리에서 판 전체로 커지고, 닫으면 그 자리로 줄어든다.
    ///
    /// 예전에는 하루 판과 한 주 판이 각자의 바탕을 들고 서로 흐려지며 바뀌어서, 다른 페이지가 겹쳐 오는 것처럼
    /// 보였다 (사용자 의견, 2026-12-15). 이제 바탕은 흐려지지 않는 **하나의 도형**이 늘어나고, 그 안의 내용만 바뀐다.
    /// 가로로 늘이지(scaleEffect) 않고 테두리를 다시 그린다 — 늘이면 둥근 모서리가 찌그러진다.
    /// 자리와 폭은 Zoom 과 같은 셈이라 늘어나는 내용과 함께 움직인다.
    /// 오늘 화면(amount 1)에서는 그리지 않는다 — 오늘 시간표는 제 바탕을 따로 가진다.
    struct GrowingSurface: View, Animatable {
        var amount: CGFloat
        let sides: Bool

        var animatableData: CGFloat {
            get { amount }
            set { amount = newValue }
        }

        var body: some View {
            GeometryReader { geo in
                let m = min(max(amount, 0), 1)
                let width = max(1, geo.size.width)
                let day = DayWeekExpansion.dayRect(in: width, sides: sides)
                let full = day.w / width
                let scale = pow(full, m)
                let along = abs(full - 1) < 0.001 ? m : (scale - 1) / (full - 1)
                DashboardSurface()
                    .frame(width: width * scale, height: geo.size.height)
                    .offset(x: day.x * along)
                    .opacity(m < 0.999 ? 1 : 0)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// **한 판을 다른 자리에 겹치도록 가로로 늘이고 줄인다.** amount 0 이면 제자리, 1 이면
    /// 하루는 창 폭 전체로 늘어나 있고, 한 주는 하루 자리로 오므라들어 있다.
    /// 그 사이는 배율을 곱으로 나눠 한 점을 두고 당겨 보는 결로 — 카메라가 다가가고 물러나는 것처럼 읽힌다.
    /// 그 동안 하루는 앞쪽에서 흐려지고 한 주는 뒤쪽에서 또렷해져, 늘어난 글씨는 거의 보이지 않는다.
    struct Zoom: ViewModifier, Animatable {
        var amount: CGFloat
        let sides: Bool
        let isWeek: Bool
        /// 다 겹쳤을 때 세로로 옮길 만큼 — 이 판의 '지금' 줄이 다른 판의 '지금' 줄에 닿도록.
        var lift: CGFloat = 0
        /// 동작 줄이기 — 늘이지 않고 흐려지기만.
        var fadesOnly = false
        var animatableData: CGFloat {
            get { amount }
            set { amount = newValue }
        }

        func body(content: Content) -> some View {
            let m = min(max(amount, 0), 1)
            // 1 - m 이 0.25 → 0.65 를 지나는 동안 떠오른다.
            let t = min(max((1 - m - 0.25) / 0.4, 0), 1)
            // 한 주는 닫혀 있어도 0 으로 두지 않는다: 완전히 투명하면 그리지 않고 건너뛰어, 여는 순간
            // 판 전체를 처음 그리느라 몇 프레임 멈췄다. 눈에 안 보일 만큼만 남겨 미리 그려 둔다.
            let opacity = max(0.004, Double(t * t * (3 - 2 * t)))
            if fadesOnly {
                content.opacity(opacity)
            } else {
                let sides = sides, isWeek = isWeek, lift = lift
                content
                    .visualEffect { view, geo in
                        let width = geo.size.width
                        let day = dayRect(in: width, sides: sides)
                        // 옮길 자리 a(폭 aw) → b(폭 bw). 한 주는 판 전체가 하루 자리로, 하루는 하루 자리가 판 전체로.
                        let (a, aw, b, bw) = isWeek ? (0, max(1, width), day.x, day.w) : (day.x, day.w, 0, max(1, width))
                        let full = bw / aw
                        let scale = pow(full, m)
                        let along = abs(full - 1) < 0.001 ? m : (scale - 1) / (full - 1)
                        return view
                            .scaleEffect(x: scale, y: 1, anchor: .leading)
                            .offset(x: a + (b - a) * along - scale * a, y: lift * along)
                    }
                    .opacity(opacity)
            }
        }
    }
}

/// 하루 시간표가 '지금' 줄의 높이(→ DayWeekExpansion.space 좌표)를 알려 줄 곳 — 어느 판의 것인지까지.
/// 상자와 판으로만 비교해, 값이 바뀌지 않는 한 아래 시간표를 다시 그리게 하지 않는다.
struct NowLineReport: Equatable {
    let alignment: DayWeekExpansion.Alignment
    let isWeek: Bool

    func callAsFunction(_ y: CGFloat) {
        if isWeek { alignment.weekNowY = y } else { alignment.dayNowY = y }
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.alignment === rhs.alignment && lhs.isWeek == rhs.isWeek
    }
}

extension EnvironmentValues {
    /// 없으면 재지 않는다.
    @Entry var nowLineReport: NowLineReport? = nil
}
