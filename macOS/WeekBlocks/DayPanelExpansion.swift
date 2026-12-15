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
// **오늘 하루가 한 주로 펼쳐진다.**
//
// '계획 보기'를 켜면 화면을 갈아 끼우지 않는다. 오늘 하루가 이번 주의 그 요일 칸 폭으로
// 좁아지며 물러나고, 한 주는 바로 그 칸에서부터 양옆으로 열린다 — 보던 하루가 한 주의
// 어디에 있는지 눈이 따라간다. 닫을 때는 거꾸로 한 주가 그 칸으로 모여 하루가 된다.

enum DayWeekExpansion {
    /// 오늘 하루 — 오늘 칸 띠로 오므라들며 사라진다.
    static func today(column: Int) -> AnyTransition {
        .modifier(active: Band(progress: 0, column: column, opening: false),
                  identity: Band(progress: 1, column: column, opening: false))
    }

    /// 한 주 — 오늘 칸 띠에서부터 양옆으로 열린다.
    static func week(column: Int) -> AnyTransition {
        .modifier(active: Band(progress: 0, column: column, opening: true),
                  identity: Band(progress: 1, column: column, opening: true))
    }

    /// 칸 하나의 폭과 그 왼쪽 끝 (전체 폭에 대한 비율).
    private static let columnWidth: CGFloat = 1 / 7
    private static func left(of column: Int) -> CGFloat { CGFloat(column) / 7 }

    /// 펼침 전체의 시계. 요일이 하나씩 붙는 박자는 `Band`가 이 시계 위에서 직접 나눈다 —
    /// 용수철에 맡기면 앞쪽 요일들이 한꺼번에 몰려 '착착착'이 뭉개진다.
    static let animation = Animation.linear(duration: 0.6)

    /// 하루가 오늘 칸으로 오므라드는 몫(앞쪽). 그 뒤에 요일들이 붙는다.
    private static let lead: CGFloat = 0.25
    /// 요일 하나가 붙는 데 걸리는 몫. 이웃 걸음과 조금 겹친다.
    private static let stepLength: CGFloat = 0.3

    /// 빠르게 들어와 끝에서 멈춘다. 붙는 순간이 또렷해야 '착'으로 읽힌다.
    private static func snap(_ t: CGFloat) -> CGFloat {
        let x = min(max(t, 0), 1)
        return 1 - pow(1 - x, 3)
    }

    /// 오늘 하루는 띠 하나로, 한 주는 **요일 칸 하나씩** 열린다.
    ///
    /// - 하루: 앞 1/4 동안 오늘 칸 띠로 오므라들며 흐려진다.
    /// - 한 주: 오늘 칸이 먼저 서고, 바로 옆 요일이 양쪽에서 동시에 '착', 그다음 요일이 '착' —
    ///   오늘에서 가까운 순서로 붙는다. 오늘이 주의 첫날(끝날)이면 한쪽으로만 차례차례 붙는다.
    ///   칸마다 오늘 쪽 가장자리에서 바깥으로 자란다.
    /// 닫을 때는 같은 시계를 거꾸로 지난다 — 먼 요일부터 떨어지고, 마지막에 하루가 편다.
    private struct Band: ViewModifier, Animatable {
        var progress: CGFloat
        let column: Int
        let opening: Bool
        var animatableData: CGFloat {
            get { progress }
            set { progress = newValue }
        }

        /// 오늘에서 가장 먼 요일까지의 걸음 수.
        private var steps: Int { max(column, 6 - column, 1) }

        /// d 걸음 떨어진 요일이 얼마나 붙었나 (0...1).
        private func attached(_ d: Int) -> CGFloat {
            if d == 0 { return 1 }
            let gap = steps > 1 ? (1 - lead - stepLength) / CGFloat(steps - 1) : 0
            let start = lead + CGFloat(d - 1) * gap
            return snap((progress - start) / stepLength)
        }

        func body(content: Content) -> some View {
            if opening {
                // 한 주 판은 가리지 않는다 — 요일 칸들이 오늘 칸 뒤에서 **실제로 미끄러져 나와**
                // 제자리에 붙는다 (→ UnfoldFromToday). 판은 하루가 오므라드는 동안 떠오르기만 한다.
                content
                    .opacity(Double(min(1, max(0, progress) / lead)))
            } else {
                let p = 1 - snap((1 - progress) / lead)
                content
                    .mask(alignment: .topLeading) {
                        GeometryReader { geo in
                            let width = geo.size.width
                            RoundedRectangle(cornerRadius: 18 * (1 - p), style: .continuous)
                                .frame(width: width * (columnWidth + (1 - columnWidth) * p))
                                .offset(x: width * left(of: column) * (1 - p))
                        }
                    }
                    .opacity(Double(p))
            }
        }
    }
}


// MARK: - 요일 칸이 오늘에서 하나씩 나온다

/// **요일 하나가 오늘 칸 뒤에서 미끄러져 나와 제자리에 '착' 붙는다.**
///
/// 계획 보기를 켠 그 순간에만(`active`) 움직인다 — 주를 넘기거나 보는 자리를 바꿀 때는 그냥 선다.
/// 모든 요일이 오늘 칸 자리에 겹쳐 시작해서, 오늘에서 가까운 요일부터 차례로 바깥으로 나간다.
/// 오늘 바로 옆 두 요일은 양쪽으로 동시에 — 오늘이 주의 첫날이면 한쪽으로만 착착착.
struct UnfoldFromToday: ViewModifier {
    let index: Int
    let todayIndex: Int?
    let axis: Axis
    /// 줄(또는 칸) 사이 간격 — 세로로 쌓인 줄은 이만큼 더 밀어야 이웃 자리에 닿는다.
    var spacing: CGFloat = 0
    let active: Bool

    @State private var p: CGFloat

    init(index: Int, todayIndex: Int?, axis: Axis, spacing: CGFloat = 0, active: Bool) {
        self.index = index
        self.todayIndex = todayIndex
        self.axis = axis
        self.spacing = spacing
        self.active = active
        let moves = active && todayIndex != nil && todayIndex != index
        _p = State(initialValue: moves ? 0 : 1)
    }

    private var distance: Int { todayIndex.map { abs(index - $0) } ?? 0 }

    func body(content: Content) -> some View {
        let shift = CGFloat((todayIndex ?? index) - index)
        let rest = 1 - p
        let horizontal = axis == .horizontal
        let gap = spacing
        content
            // 아직 나오는 중인 칸은 밑이 비치지 않게 판 색을 깐다 — 겹친 칸들이 한 장처럼 보인다.
            .background { if rest > 0.001 { Color.surface } }
            .visualEffect { view, proxy in
                view.offset(x: horizontal ? shift * (proxy.size.width + gap) * rest : 0,
                            y: horizontal ? 0 : shift * (proxy.size.height + gap) * rest)
            }
            .opacity(distance == 0 ? 1 : Double(min(1, p * 2.5)))
            // 오늘에 가까운 칸이 위에 — 먼 칸은 그 밑에서 빠져나온다.
            .zIndex(Double(-distance))
            .onAppear {
                guard p < 1 else { return }
                let delay = 0.14 + Double(distance - 1) * 0.075
                withAnimation(.spring(response: 0.28, dampingFraction: 0.72).delay(delay)) { p = 1 }
            }
    }
}
