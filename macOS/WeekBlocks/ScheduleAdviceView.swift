//
//  ScheduleAdviceView.swift
//  무지개 공방
//
//  **일정 조정 제안** — 이번 주에 세워 둔 것 중 옮기면 나은 것을 보여 준다 (→ TimeAdvisor.proposals).
//
//  겹친 것, 꽉 찬 날의 것, 이런 일을 잘 못 끝내던 시간에 선 것. 줄마다 왜 옮기자는지 말하고,
//  사람이 누른 것만 옮긴다. 옮긴 것은 창의 되돌리기(⌘Z)로 되돌아간다.
//
//  ⚠️ 제안은 **바깥(ContentView)이 셈해서 넘긴다.** 루틴을 그날만 옮기거나 숨긴 것까지 아는 것은
//     시간표를 그리는 그 화면이고(→ ContentView.daySegments), 하나를 옮기면 @Query 가 바뀌어
//     이 시트가 새 제안으로 다시 그려진다. 여기서 따로 셈하면 시간표와 다른 말을 하게 된다.
//

import SwiftUI
import SwiftData

struct ScheduleAdviceView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    let proposals: [TimeAdvisor.Proposal]
    /// 이번 주의 블록 — 제안의 열쇠(`dragToken`)로 찾아 옮긴다.
    let blocks: [PlanBlock]

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 4) {
                Text("일정 조정 제안")
                    .font(.title3.weight(.medium))
                Text("이번 주에 세워 둔 것 중 옮기면 나은 것입니다. 누른 것만 옮깁니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)

            Divider()

            if proposals.isEmpty {
                ContentUnavailableView(
                    "지금은 옮길 것이 없습니다",
                    systemImage: "checkmark.circle",
                    description: Text("겹치는 일정도, 꽉 찬 날도 없습니다.")
                )
                .frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(proposals) { proposal in
                            row(proposal)
                                .transition(.row)
                        }
                    }
                    .padding(16)
                }
                .frame(maxHeight: .infinity)
                .animation(Motion.row, value: proposals.map(\.id))
            }

            Divider()

            HStack {
                Spacer()
                Button("닫기") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                if proposals.count > 1 {
                    Button("모두 옮기기") { applyAll() }
                        .keyboardShortcut(.defaultAction)
                        .buttonStyle(.borderedProminent)
                }
            }
            .padding(20)
        }
    }

    private func row(_ p: TimeAdvisor.Proposal) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: p.reason.systemImage)
                .font(.title3)
                .foregroundStyle(tint(p.reason))
                .frame(width: 28)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(p.title)
                    .font(.body.weight(.semibold))
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Text(Self.when(day: p.fromDay, start: p.fromStart, band: p.fromBand, duration: p.duration))
                        .foregroundStyle(.secondary)
                    Image(systemName: "arrow.right")
                        .imageScale(.small)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(Text("옮길 자리"))
                    Text(Self.when(day: p.toDay, start: p.toStart, band: p.fromBand, duration: p.duration))
                        .fontWeight(.medium)
                }
                .font(.body)
                .monospacedDigit()
                Text(p.reason.text)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button("옮기기") { apply([p]) }
                .accessibilityLabel(Text("\(p.title) 옮기기"))
        }
        .padding(12)
        .background(Color.primary.opacity(0.04), in: .soft(Corner.card))
        .accessibilityElement(children: .contain)
    }

    private func tint(_ reason: TimeAdvisor.Reason) -> Color {
        switch reason {
        case .overlap, .overloaded: .orange
        case .habit, .kind, .open, .compact: .accentColor
        }
    }

    /// "화요일 14:00–15:30" · 시각을 안 정한 것은 "화요일 오후".
    static func when(day: DayOfWeek, start: Double, band: TimeBand, duration: Double) -> String {
        if start >= 0 {
            return "\(day.longLabel) \(formatHour(start))–\(formatHour(start + duration))"
        }
        return "\(day.longLabel) \(band.shortLabel)"
    }

    // MARK: 옮기기

    private func applyAll() {
        apply(proposals)
        dismiss()
    }

    private func apply(_ list: [TimeAdvisor.Proposal]) {
        var changed = false
        for p in list {
            guard let block = PlanBlock.matching(dragToken: p.id, in: blocks) else { continue }
            block.move(to: p.toDay)
            block.startHour = p.toStart
            // 시각이 있으면 시간대는 거기서 따라 나온다 (→ BlockEditorView.save 와 같은 규칙).
            if p.toStart >= 0 { block.timeBand = TimeBand.containing(p.toStart) }
            changed = true
        }
        guard changed else { return }
        Haptic.snap()
        withAnimation(Motion.card) { try? context.save() }
    }
}
