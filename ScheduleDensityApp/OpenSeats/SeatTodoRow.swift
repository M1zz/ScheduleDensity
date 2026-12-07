//
//  SeatTodoRow.swift
//  ScheduleDensityApp
//
//  새 디자인의 할 일 줄. 종류는 셋이고 모양으로 갈린다 (색만이 아니다):
//    - 오늘 놓아 둔 일: 흰 줄
//    - 조각: 노란 줄에 번개 (5분이 나면 집는 것). 글자는 먹색.
//    - 덩어리: 흰 줄. 끝에 놓은 날 또는 '날 정하기'.
//

import SwiftUI

/// '날 정하기'로 열 대상.
struct SeatPlanTarget: Identifiable {
    let token: String
    let day: Date
    var id: String { token }
}

struct SeatTodoRow<Trailing: View>: View {
    enum Kind { case placed, piece, chunk }

    let title: String
    var subtitle: String? = nil
    /// 누르면 여는 할 일 (단계 줄이면 그 뿌리).
    let root: BacklogItem
    let kind: Kind
    var duration: String? = nil
    let onDone: () -> Void
    @ViewBuilder var trailing: () -> Trailing

    private var ink: Color { kind == .piece ? Seat.pieceInk : Seat.ink }
    private var sub: Color { kind == .piece ? Seat.pieceInk : Seat.sub }

    var body: some View {
        HStack(spacing: 12) {
            Button(action: onDone) {
                Image(systemName: kind == .piece ? "bolt.square" : "square")
                    .font(.system(size: 22))
                    .foregroundStyle(ink)
                    .frame(minWidth: 30, minHeight: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(title) 끝내기")

            TodoDetailLink(root: root) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title)
                            .fontWeight(kind == .chunk ? .regular : .semibold)
                            .foregroundStyle(ink)
                            .lineLimit(2)
                        if let subtitle {
                            Text(subtitle)
                                .font(.footnote)
                                .foregroundStyle(sub)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    if let duration {
                        Text(duration)
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(sub)
                    }
                }
                .contentShape(Rectangle())
                .accessibilityElement(children: .combine)
            }

            trailing()
        }
        .padding(.vertical, 2)
    }
}

extension SeatTodoRow where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil, root: BacklogItem, kind: Kind,
         duration: String? = nil, onDone: @escaping () -> Void) {
        self.init(title: title, subtitle: subtitle, root: root, kind: kind,
                  duration: duration, onDone: onDone, trailing: { EmptyView() })
    }
}
