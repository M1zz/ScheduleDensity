//
//  ScheduleAdviceSheet.swift
//  ScheduleDensityApp
//
//  **일정 조정 제안** — 맥 '무지개 공방'과 같은 계산(→ Shared/TimeAdvisor.swift)으로, 오늘부터 이레 동안
//  옮기면 나은 블록을 보여 준다. 겹친 것 · 꽉 찬 날의 것 · 흩어진 빈 시간을 모으는 것(조각 모음) ·
//  잘 못 끝내던 시간대의 것. 줄마다 왜 옮기자는지 말하고, 사람이 누른 것만 옮긴다.
//
//  맥처럼 제안이 있을 때만 첫 화면에 배지 단추가 서고, 없으면 '⋯' 메뉴에서 연다 (→ TodoView).
//

import SwiftUI

struct ScheduleAdviceSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var advice = WeekBlocksStore.Advice()
    @State private var loaded = false

    var body: some View {
        NavigationStack {
            Group {
                if loaded && advice.proposals.isEmpty {
                    ContentUnavailableView(
                        "지금은 옮길 것이 없습니다",
                        systemImage: "checkmark.circle",
                        description: Text("겹치는 일정도, 꽉 찬 날도 없습니다."))
                } else {
                    List {
                        Section {
                            ForEach(advice.proposals) { p in
                                row(p)
                            }
                        } footer: {
                            Text("오늘부터 이레 동안 세워 둔 것 중 옮기면 나은 것입니다. 누른 것만 옮깁니다.")
                                .font(.body)
                        }
                    }
                    .animation(.snappy, value: advice.proposals.map(\.id))
                }
            }
            .navigationTitle("일정 조정 제안")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") { dismiss() }
                }
                if advice.proposals.count > 1 {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("모두 옮기기") {
                            apply(advice.proposals)
                            dismiss()
                        }
                    }
                }
            }
            .onAppear(perform: reload)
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
                Text(verbatim: "\(when(day: p.fromDay, start: p.fromStart, band: p.fromBand, duration: p.duration)) → \(when(day: p.toDay, start: p.toStart, band: p.fromBand, duration: p.duration))")
                    .font(.body)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Text(p.reason.text)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("옮기기") { apply([p]) }
                    .buttonStyle(.bordered)
                    .font(.body)
                    .padding(.top, 4)
                    .accessibilityLabel(Text("\(p.title) 옮기기"))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 4)
    }

    private func tint(_ reason: TimeAdvisor.Reason) -> Color {
        switch reason {
        case .overlap, .overloaded: .orange
        case .habit, .kind, .open, .compact: .accentColor
        }
    }

    /// "12월 17일 (수) 14:00–15:30" · 시각을 안 정한 것은 시간대 이름.
    private func when(day: DayOfWeek, start: Double, band: TimeBand, duration: Double) -> String {
        let date = advice.dates[day].map { $0.formatted(.dateTime.month().day().weekday(.abbreviated)) } ?? day.longLabel
        if start >= 0 { return "\(date) \(formatHour(start))–\(formatHour(start + duration))" }
        return "\(date) \(band.shortLabel)"
    }

    private func apply(_ list: [TimeAdvisor.Proposal]) {
        guard WeekBlocksStore.shared.apply(list, dates: advice.dates) else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        withAnimation(.snappy) { reload() }
    }

    private func reload() {
        advice = WeekBlocksStore.shared.scheduleAdvice()
        loaded = true
    }
}
