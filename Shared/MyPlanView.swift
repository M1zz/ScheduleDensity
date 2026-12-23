//
//  MyPlanView.swift
//
//  **내 요금제 한 장.** 설정 맨 위의 요금제 줄을 누르면 나온다 — 홀로그램 회원 카드와, 그 칸이 여는 것들.
//  무지개(아이폰)와 무지개 공방(맥)이 함께 쓴다. 무엇이 열리는지는 앱마다 다르니 앱이 준다.
//
//  ⚠️ 카드의 등급은 **앱이 아는 칸**으로 정한다. LeeoKit 의 `LeeoMemberCardRow` 는 이 앱의 영수증만 봐서,
//     다른 쪽 앱에서 샀거나 언제나 평생 패스로 열린 사람에게는 카드가 서지 않았다.
//

import SwiftUI
import LeeoKit

/// 칸이 여는 것 하나. 페이월과 '내 요금제' 화면이 같은 목록을 읽는다.
struct PlanItem {
    let icon: String
    let title: Text
    var note: Text?
}

struct MyPlanView: View {
    let appName: String
    /// 유료 칸의 이름이자 카드 등급의 열쇠: "Plus" · "Pro".
    let planName: String
    let summary: String
    let items: [PlanItem]

    @ObservedObject private var membership = LeeoMembership.shared

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                LeeoMemberCard(appName: appName, tier: planName,
                               grade: .of(planID: planName, supporter: membership.supporter),
                               caption: membership.supporter?.title)
                    .frame(maxWidth: 340)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)

                Text(summary)
                    .font(.body)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: 20) {
                    ForEach(items.indices, id: \.self) { row(items[$0]) }
                }
            }
            .frame(maxWidth: 520, alignment: .leading)
            .padding(20)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(Text(verbatim: planName))
    }

    private func row(_ item: PlanItem) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 14) {
            Image(systemName: item.icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(.tint)
                .frame(width: 26)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                item.title.font(.body.weight(.semibold))
                if let note = item.note {
                    note.font(.body).foregroundStyle(.secondary)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
