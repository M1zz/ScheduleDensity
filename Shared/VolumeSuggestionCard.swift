//
//  VolumeSuggestionCard.swift
//  아이폰 · 맥이 함께 쓴다.
//
//  새 할 일을 적고 볼륨을 고르면 뜨는 **제안 한 장** — "이때 하면 어때요?"
//  글은 날짜 한 줄뿐이고, 나머지는 블록 그림이 말한다: 날마다 세로 여덟 칸(한 칸 = 1시간),
//  이미 잡힌 시간은 회색, 이 일이 들어갈 자리는 색. 상태를 보는 그림은 늘 떠 있지 않고
//  **정할 때만** 나온다.
//

import LeeoHolidays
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

    @Environment(\.colorScheme) private var colorScheme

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
        let holidays = self.holidays
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .bottom, spacing: 4) {
                ForEach(days, id: \.self) { day in
                    column(day, isPlanned: planned.contains(day),
                           isRest: Calendar.current.isDateInWeekend(day) || holidays.contains { $0.days.contains(day) })
                        .frame(maxWidth: .infinity)
                }
            }
            // 빨간 날이 왜 빨간지. 칸이 좁아 이름은 그림 아래 한 줄로 적는다.
            if !holidays.isEmpty {
                Text(verbatim: holidayLine(holidays))
                    .font(.body)
                    .foregroundStyle(restInk)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: [VolumeSuggestionText.when(plan), holidayLine(holidays)]
            .filter { !$0.isEmpty }.joined(separator: ", ")))
    }

    /// 보이는 날들 가운데 공휴일. '설날 연휴 · 설날 · 설날 연휴' 처럼 이어지는 것은 짧은 이름 하나로 묶는다.
    private var holidays: [(name: String, days: [Date])] {
        var result: [(name: String, days: [Date])] = []
        for day in days {
            guard let name = PublicHolidays.name(on: day) else { continue }
            if let last = result.last, let previous = last.days.last,
               Calendar.current.dateComponents([.day], from: previous, to: day).day == 1,
               name.hasPrefix(last.name) || last.name.hasPrefix(name) {
                result[result.count - 1] = (name.count < last.name.count ? name : last.name, last.days + [day])
            } else {
                result.append((name, [day]))
            }
        }
        return result
    }

    private func holidayLine(_ holidays: [(name: String, days: [Date])]) -> String {
        let style = Date.FormatStyle.dateTime.month(.defaultDigits).day()
        return holidays.map { holiday in
            let ends = [holiday.days.first, holiday.days.count > 1 ? holiday.days.last : nil].compactMap { $0?.formatted(style) }
            return ends.joined(separator: "–") + " " + holiday.name
        }
        .joined(separator: " · ")
    }

    /// 쉬는 날의 빨강. 시스템 빨강은 글자로 쓰기에 대비가 모자라 한 단 진하게 (→ 무지개 날짜 칸과 같은 값).
    private var restInk: Color {
        colorScheme == .dark ? Color(red: 1.0, green: 0.45, blue: 0.42) : Color(red: 0.75, green: 0.1, blue: 0.08)
    }

    private func column(_ day: Date, isPlanned: Bool, isRest: Bool) -> some View {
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
            VStack(spacing: 0) {
                Text(day.formatted(.dateTime.weekday(.narrow)))
                    .foregroundStyle(isRest ? restInk : isPlanned ? accent : .secondary)
                Text(verbatim: Calendar.current.component(.day, from: day).formatted())
                    .monospacedDigit()
                    .foregroundStyle(isRest ? restInk : isPlanned ? accent : .primary)
            }
            .font(.body.weight(isToday || isPlanned ? .bold : .regular))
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
    /// 좁은 칸(맥의 할 일 카드 아래)에서는 옆으로 밀지 않고 다음 줄로 넘긴다.
    var wraps = false
    /// 주어지면 칩 끝에 '안 정하기' ✕ 가 선다.
    var onDismiss: (() -> Void)? = nil
    let onPick: (VolumeChoice) -> Void

    var body: some View {
        Group {
            if wraps {
                ChipFlow(spacing: 6) { chips }
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) { chips }
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("걸리는 시간"))
    }

    @ViewBuilder
    private var chips: some View {
        ForEach(VolumeChoice.allCases) { choice in
            Button { onPick(choice) } label: {
                Text(choice.label)
                    .font(.body.weight(.medium))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(accent.opacity(0.12), in: Capsule())
                    .foregroundStyle(accent)
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
        }
        if let onDismiss {
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.body)
                    .padding(7)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .accessibilityLabel(Text("닫기"))
        }
    }
}

/// 칩을 왼쪽부터 놓고, 자리가 모자라면 다음 줄로 넘긴다.
private struct ChipFlow: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? .infinity
        let (frames, height) = place(subviews, in: width)
        let used = frames.map(\.maxX).max() ?? 0
        return CGSize(width: width.isFinite ? width : used, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let (frames, _) = place(subviews, in: bounds.width)
        for (view, frame) in zip(subviews, frames) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.midY),
                       anchor: .leading, proposal: ProposedViewSize(frame.size))
        }
    }

    private func place(_ subviews: Subviews, in width: CGFloat) -> ([CGRect], CGFloat) {
        var frames: [CGRect] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return (frames, y + rowHeight)
    }
}
