//
//  Surface.swift
//  WeekBlocks
//
//  **창 바탕 위에 가는 테두리로 묶은 판.**
//
//  창 바탕은 시스템 창 바탕색 그대로다. 한 묶음(요일 칸·할 일·루틴·시간축)은 시스템의
//  내용 바탕색(목록·글 상자와 같은 색)에 가는 구분선 테두리를 둘러 묶는다 — 그림자로
//  띄우지 않는다. 색은 모두 시스템 색이라 밝은·어두운 모양과 손쉬운 사용 ▸ 대비 증가를
//  시스템이 맞춘다.
//

import SwiftUI

extension Color {
    /// 한 묶음을 담는 판의 바탕. 목록·글 상자와 같은 시스템 내용 바탕색.
    static let surface = Color(nsColor: .controlBackgroundColor)

    /// **작은 보조 글씨.** 시스템 `.secondary` 는 흰 바탕에서 대비가 4:1 에 못 미쳐, 10~13pt 글씨는
    /// 손쉬운 사용 점검의 기준(4.5:1)에 걸린다. 본문보다 물러나 보이되 읽히는 만큼만 흐리다.
    static let secondaryText = Color.primary.opacity(0.8)

    /// 판의 가장자리. 시스템 구분선 색.
    static let surfaceEdge = Color(nsColor: .separatorColor)
}

/// 판의 **바탕**. `.background { DashboardSurface() }`로 깐다.
struct DashboardSurface: View {
    var radius: CGFloat = Corner.panel

    var body: some View {
        RoundedRectangle.soft(radius)
            .fill(Color.surface)
            .overlay(RoundedRectangle.soft(radius).strokeBorder(Color.surfaceEdge, lineWidth: 1))
    }
}

extension View {
    /// 한 묶음(할 일·루틴·시간축)을 판 하나로 묶는다.
    func dashboardPanel(padding: CGFloat = 16) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { DashboardSurface() }
    }
}

// MARK: - 떠 있는 것의 바탕

/// 시간표 **위에 떠 있는** 조각(블록 그리는 창·겹침 알약·접기 단추)의 바탕.
///
/// 평소에는 반투명 재질이라 아래 시간표가 비친다 — 무엇 위에 떠 있는지가 보인다.
/// 손쉬운 사용 ▸ 투명도 줄이기를 켠 사람에게는 비치는 무늬가 글씨를 흐리는 소음이라
/// **카드와 같은 불투명 색**으로 깐다. 시스템이 재질을 회색으로 바꿔 주기는 하지만,
/// 그러면 이 앱의 카드와 결이 달라져 떠 있는 것만 다른 앱처럼 보인다.
struct FloatingBackdrop<S: InsettableShape>: ViewModifier {
    let shape: S
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        if reduceTransparency {
            content.background(Color.surface, in: shape)
        } else {
            content.background(.regularMaterial, in: shape)
        }
    }
}

extension View {
    /// 시간표 위에 떠 있는 조각의 바탕 (→ FloatingBackdrop).
    func floatingBackdrop<S: InsettableShape>(in shape: S) -> some View {
        modifier(FloatingBackdrop(shape: shape))
    }
}
