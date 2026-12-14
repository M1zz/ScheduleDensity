//
//  VolumeSuggestionCard.swift
//  아이폰 · 맥이 함께 쓴다.
//
//  새 할 일을 적고 볼륨을 고르면 뜨는 **제안 한 장** — "이때 하면 어때요?"
//  글은 날짜 한 줄뿐이고, 나머지는 블록 그림이 말한다: 날마다 세로 여덟 칸(한 칸 = 1시간),
//  이미 잡힌 시간은 회색, 이 일이 들어갈 자리는 색. 상태를 보는 그림은 늘 떠 있지 않고
//  **정할 때만** 나온다.
//

import SwiftUI

struct VolumeSuggestionCard: View {
    let title: String
    let plan: VolumePlan
    /// 그날 이미 잡힌 시간 (그날 0시를 받는다).
    let used: (Date) -> Double
    var accent: Color = .accentColor
    var taken: Color = Color.secondary.opacity(0.35)
    let onAccept: () -> Void
    let onLater: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("이때 하면 어때요?")
                    .font(.headline)
                Text(VolumeSuggestionText.when(plan))
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VolumeBlocksView(plan: plan, used: used, accent: accent, taken: taken)

            HStack(spacing: 10) {
                Button(action: onLater) {
                    Text("나중에").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                Button(action: onAccept) {
                    Text("이렇게 할게요").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(accent)
            }
            .controlSize(.large)
        }
        .accessibilityElement(children: .contain)
    }
}

/// 제안의 날짜 한 줄.
enum VolumeSuggestionText {
    static func when(_ plan: VolumePlan) -> String {
        let hours = formatDuration(plan.hoursPerDay)
        let cal = Calendar.current
        let style = Date.FormatStyle.dateTime.month(.abbreviated).day().weekday(.abbreviated)
        if plan.days.count == 1 {
            return String(localized: "\(plan.start.formatted(style)) · \(hours)")
        }
        let consecutive = zip(plan.days, plan.days.dropFirst()).allSatisfy {
            cal.dateComponents([.day], from: $0, to: $1).day == 1
        }
        if consecutive {
            return String(localized: "\(plan.start.formatted(style)) – \(plan.end.formatted(style)) · 하루 \(hours)")
        }
        let list = plan.days.map { $0.formatted(style) }.formatted(.list(type: .and, width: .narrow))
        return String(localized: "\(list) · 하루 \(hours)")
    }
}

/// 날마다 세로 여덟 칸. 회색 = 이미 잡힌 시간, 색 = 이 일이 들어갈 자리.
/// 오늘부터 제안의 마지막 날까지, 적어도 이레를 보인다 (가장 길게 열나흘).
struct VolumeBlocksView: View {
    let plan: VolumePlan
    let used: (Date) -> Double
    var accent: Color = .accentColor
    var taken: Color = Color.secondary.opacity(0.35)

    private var cells: Int { Int(VolumePlanner.dayCapacity) }

    private var days: [Date] {
        let cal = Calendar.current
        let first = min(cal.startOfDay(for: Date()), plan.start)
        let span = (cal.dateComponents([.day], from: first, to: plan.end).day ?? 0) + 1
        let count = min(VolumePlanner.searchDays, max(7, span))
        return (0..<count).compactMap { cal.date(byAdding: .day, value: $0, to: first) }
    }

    var body: some View {
        let planned = Set(plan.days)
        HStack(alignment: .bottom, spacing: 4) {
            ForEach(days, id: \.self) { day in
                column(day, isPlanned: planned.contains(day))
                    .frame(maxWidth: .infinity)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(VolumeSuggestionText.when(plan)))
    }

    private func column(_ day: Date, isPlanned: Bool) -> some View {
        // 칸 단위로 반올림해 그린다 — 블록이라 반 칸은 없다. 제안은 언제나 보이게 맨 위로 올린다.
        let usedCells = min(cells, Int(used(day).rounded()))
        let mine = isPlanned ? max(1, Int(plan.hoursPerDay.rounded())) : 0
        let mineStart = min(usedCells, cells - mine)
        let isToday = Calendar.current.isDateInToday(day)
        return VStack(spacing: 2) {
            ForEach((0..<cells).reversed(), id: \.self) { i in
                RoundedRectangle(cornerRadius: 3, style: .continuous)
                    .fill(fill(i, usedCells: usedCells, mineStart: mineStart, mine: mine))
                    .frame(height: 9)
            }
            Text(day.formatted(.dateTime.weekday(.narrow)))
                .font(.body.weight(isToday ? .bold : .regular))
                .foregroundStyle(isPlanned ? accent : .secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.top, 4)
        }
    }

    private func fill(_ i: Int, usedCells: Int, mineStart: Int, mine: Int) -> Color {
        if i >= mineStart && i < mineStart + mine { return accent }
        if i < usedCells { return taken }
        return Color.secondary.opacity(0.10)
    }
}

/// 볼륨 칩 한 줄 — 금방 · 30분 · 1시간 · 2시간 · 반나절 · 하루 종일.
struct VolumeChipsRow: View {
    var accent: Color = .accentColor
    let onPick: (VolumeChoice) -> Void

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(VolumeChoice.allCases) { choice in
                    Button { onPick(choice) } label: {
                        Text(choice.label)
                            .font(.body.weight(.medium))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(accent.opacity(0.12), in: Capsule())
                            .foregroundStyle(accent)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("걸리는 시간"))
    }
}
