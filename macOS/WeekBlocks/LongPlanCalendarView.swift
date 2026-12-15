//
//  LongPlanCalendarView.swift
//  무지개 공방
//
//  **장기 플랜을 한눈에 — 몇 달짜리 요약 달력.**
//
//  도구 막대의 '장기 플랜'을 누르면 펴진다. 이번 달부터 넉 달을 달력으로 늘어놓고,
//  장기 플랜마다 기간만큼 그 플랜의 색 막대를 긋고 이름을 적는다. 무엇이 언제부터 언제까지인지,
//  어느 주에 몇 개가 겹치는지가 한 장에 보인다 (사용자 의견, 2026-12-15).
//
//  · 한 주 줄마다 막대를 줄(레인)에 나눠 담는다. 세 줄을 넘으면 그 주 아래에 "외 N개".
//  · 막대를 누르면 그 플랜을 고친다. 빈 날을 두 번 누르면 그날부터 새 플랜.
//  · 하루하루의 블록은 세우지 않는다 — 여기는 오래 이어지는 일만 본다.
//

import SwiftData
import SwiftUI

struct LongPlanCalendarView: View {
    let events: [RainbowEvent]
    let sundayFirst: Bool
    let onOpen: (RainbowEvent) -> Void
    let onAdd: (Date) -> Void

    /// 첫 달이 이번 달에서 몇 달 떨어졌는가.
    @State private var monthOffset = 0

    private static let monthCount = 4
    private static let maxLanes = 3

    private var calendar: Calendar {
        var cal = Calendar.current
        cal.firstWeekday = sundayFirst ? 1 : 2
        return cal
    }

    private var firstMonth: Date {
        let cal = calendar
        let thisMonth = cal.date(from: cal.dateComponents([.year, .month], from: Date())) ?? Date()
        return cal.date(byAdding: .month, value: monthOffset, to: thisMonth) ?? thisMonth
    }

    private var months: [Date] {
        (0..<Self.monthCount).compactMap { calendar.date(byAdding: .month, value: $0, to: firstMonth) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Button { withAnimation(Motion.screen) { monthOffset -= Self.monthCount } } label: {
                    Label { Text("이전") } icon: { Image(systemName: "chevron.backward") }
                        .labelStyle(.iconOnly)
                }
                .help(Text("이전"))
                Text(rangeTitle)
                    .font(.title3.weight(.semibold))
                    .contentTransition(.numericText())
                Button { withAnimation(Motion.screen) { monthOffset += Self.monthCount } } label: {
                    Label { Text("다음") } icon: { Image(systemName: "chevron.forward") }
                        .labelStyle(.iconOnly)
                }
                .help(Text("다음"))
                Spacer(minLength: 0)
            }
            .buttonStyle(.borderless)

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 420), spacing: 22, alignment: .top)],
                      alignment: .leading, spacing: 22) {
                ForEach(months, id: \.self) { month in
                    MonthView(month: month,
                              calendar: calendar,
                              events: events,
                              maxLanes: Self.maxLanes,
                              onOpen: onOpen,
                              onAdd: onAdd)
                }
            }
            .id(monthOffset)
            .transition(.opacity)
        }
    }

    private var rangeTitle: String {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("yMMM")
        let last = months.last ?? firstMonth
        return "\(f.string(from: firstMonth)) – \(f.string(from: last))"
    }
}

// MARK: - 한 달

private struct MonthView: View {
    let month: Date
    let calendar: Calendar
    let events: [RainbowEvent]
    let maxLanes: Int
    let onOpen: (RainbowEvent) -> Void
    let onAdd: (Date) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
            HStack(spacing: 0) {
                ForEach(weekdaySymbols, id: \.self) { symbol in
                    Text(symbol)
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            VStack(spacing: 0) {
                ForEach(weeks, id: \.self) { weekStart in
                    WeekRow(weekStart: weekStart,
                            month: month,
                            calendar: calendar,
                            events: events,
                            maxLanes: maxLanes,
                            onOpen: onOpen,
                            onAdd: onAdd)
                    Divider().opacity(0.5)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private var title: String {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("MMMM")
        return f.string(from: month)
    }

    /// 요일 머리 — 그 사람이 고른 한 주의 첫날부터.
    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

    /// 이 달에 걸친 주들의 첫날.
    private var weeks: [Date] {
        guard let range = calendar.range(of: .day, in: .month, for: month),
              let firstWeek = calendar.dateInterval(of: .weekOfYear, for: month)?.start,
              let lastDay = calendar.date(byAdding: .day, value: range.count - 1, to: month)
        else { return [] }
        var result: [Date] = []
        var cursor = firstWeek
        while cursor <= lastDay {
            result.append(cursor)
            guard let next = calendar.date(byAdding: .day, value: 7, to: cursor) else { break }
            cursor = next
        }
        return result
    }
}

// MARK: - 한 주 줄

private struct WeekRow: View {
    let weekStart: Date
    let month: Date
    let calendar: Calendar
    let events: [RainbowEvent]
    let maxLanes: Int
    let onOpen: (RainbowEvent) -> Void
    let onAdd: (Date) -> Void

    private static let barHeight: CGFloat = 22
    private static let barSpacing: CGFloat = 3

    /// 한 주 안의 막대 하나 — 그 주에서 처음 걸친 날부터 마지막 걸친 날까지.
    struct Bar: Identifiable {
        let event: RainbowEvent
        let first: Int
        let last: Int
        /// 지난주에서 이어져 왔는가 / 다음 주로 이어지는가 — 끝을 둥글리지 않는다.
        let continuesBefore: Bool
        let continuesAfter: Bool
        var lane = 0
        var id: String { event.uuid }
    }

    private var days: [Date] {
        (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: weekStart) }
    }

    private func inMonth(_ day: Date) -> Bool {
        calendar.isDate(day, equalTo: month, toGranularity: .month)
    }

    /// 막대를 레인에 나눠 담는다 — 먼저 시작하고 긴 것부터, 비어 있는 가장 위 레인에.
    private var bars: [Bar] {
        let days = days
        var result: [Bar] = []
        for event in events {
            // 이 달 밖의 날은 그 달 칸에서 그리지 않는다 — 옆 달에서 그린다.
            let hits = days.indices.filter { inMonth(days[$0]) && event.spans(days[$0]) }
            guard let first = hits.first, let last = hits.last else { continue }
            let before = calendar.date(byAdding: .day, value: -1, to: days[first]).map(event.spans) ?? false
            let after = calendar.date(byAdding: .day, value: 1, to: days[last]).map(event.spans) ?? false
            result.append(Bar(event: event, first: first, last: last,
                              continuesBefore: before, continuesAfter: after))
        }
        result.sort { ($0.first, -($0.last - $0.first)) < ($1.first, -($1.last - $1.first)) }
        var laneEnds: [Int] = []
        for i in result.indices {
            if let lane = laneEnds.firstIndex(where: { $0 < result[i].first }) {
                laneEnds[lane] = result[i].last
                result[i].lane = lane
            } else {
                laneEnds.append(result[i].last)
                result[i].lane = laneEnds.count - 1
            }
        }
        return result
    }

    var body: some View {
        let bars = bars
        let shown = bars.filter { $0.lane < maxLanes }
        let hidden = bars.count - shown.count
        let lanes = min(maxLanes, (bars.map(\.lane).max() ?? -1) + 1)
        VStack(alignment: .leading, spacing: 4) {
            // 날짜 숫자
            HStack(spacing: 0) {
                ForEach(days, id: \.self) { day in
                    dayNumber(day)
                        .frame(maxWidth: .infinity)
                }
            }
            // 막대
            GeometryReader { geo in
                let cell = geo.size.width / 7
                ZStack(alignment: .topLeading) {
                    ForEach(shown) { bar in
                        barView(bar)
                            .frame(width: cell * CGFloat(bar.last - bar.first + 1) - 4,
                                   height: Self.barHeight)
                            .offset(x: cell * CGFloat(bar.first) + 2,
                                    y: CGFloat(bar.lane) * (Self.barHeight + Self.barSpacing))
                    }
                }
            }
            .frame(height: CGFloat(lanes) * (Self.barHeight + Self.barSpacing))
            if hidden > 0 {
                Text("외 \(hidden)개")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .help(bars.filter { $0.lane >= maxLanes }.map(\.event.title).joined(separator: ", "))
            }
        }
        .padding(.vertical, 6)
        .frame(minHeight: 44, alignment: .top)
    }

    @ViewBuilder
    private func dayNumber(_ day: Date) -> some View {
        if inMonth(day) {
            let isToday = calendar.isDateInToday(day)
            Text(day.formatted(.dateTime.day()))
                .font(.body.monospacedDigit())
                .fontWeight(isToday ? .bold : .regular)
                .foregroundStyle(isToday ? Color.white : Color.primary)
                .padding(.horizontal, 6)
                .background {
                    if isToday { Capsule().fill(Color.accentColor) }
                }
                .contentShape(Rectangle())
                .onTapGesture(count: 2) { onAdd(calendar.startOfDay(for: day)) }
                .help(Text("장기 플랜 추가"))
                .accessibilityAction(named: Text("장기 플랜 추가")) { onAdd(calendar.startOfDay(for: day)) }
        } else {
            Text(" ").font(.body).accessibilityHidden(true)
        }
    }

    private func barView(_ bar: Bar) -> some View {
        let color = Color(hex: bar.event.colorHex) ?? .accentColor
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: bar.continuesBefore ? 0 : 6,
            bottomLeadingRadius: bar.continuesBefore ? 0 : 6,
            bottomTrailingRadius: bar.continuesAfter ? 0 : 6,
            topTrailingRadius: bar.continuesAfter ? 0 : 6)
        return Button { onOpen(bar.event) } label: {
            Text(bar.event.title)
                .font(.body)
                .lineLimit(1)
                .foregroundStyle(.primary)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .background(shape.fill(color.opacity(0.28)))
                .overlay(shape.strokeBorder(color.opacity(0.7), lineWidth: 1))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .help(Text(bar.event.title))
        .accessibilityLabel(Text(bar.event.title))
    }
}

// MARK: - 고치는 플랜 하나를 달력으로 (→ RainbowEventEditor)

/// **장기 플랜 고치기 창 맨 위의 작은 달력.** 지금 고르는 값(시작 · 끝 · 요일 · 반복 · 회차)대로
/// 하는 날은 플랜 색으로 진하게, 기간 안에서 쉬는 날은 옅게 칠한다 — 고치는 대로 바로 바뀐다
/// (사용자 의견, 2026-12-15). 저장 전의 값이라 모델(RainbowEvent.occurs)과 같은 셈을 여기서 한 번 더 한다.
struct PlanPreviewCalendar: View {
    let start: Date
    let end: Date
    let isInfinite: Bool
    /// Calendar weekday (1=일 … 7=토). 비어 있으면 매일.
    let weekdays: Set<Int>
    let repeatWeeks: Int
    /// 35일 패턴 (아이폰에서 만든 것). 있으면 요일 · 반복 대신.
    let pattern: [Bool]?
    /// 회차가 있으면 그날들만.
    let sessionDates: [Date]
    let excluded: Set<Date>
    let colorHex: String

    @AppStorage(WeekStartSetting.key) private var sundayFirst = false

    /// 한 번에 그리는 달은 여섯까지 — 끝없는 플랜은 시작부터 석 달.
    private static let maxMonths = 6

    private var calendar: Calendar {
        var cal = Calendar.current
        cal.firstWeekday = sundayFirst ? 1 : 2
        return cal
    }

    private var first: Date {
        let cal = calendar
        if let s = sessionDates.min() { return cal.startOfDay(for: s) }
        return cal.startOfDay(for: start)
    }

    private var last: Date {
        let cal = calendar
        if let s = sessionDates.max() { return cal.startOfDay(for: s) }
        if isInfinite { return cal.date(byAdding: .day, value: 365, to: first) ?? first }
        return cal.startOfDay(for: max(end, start))
    }

    private var months: [Date] {
        let cal = calendar
        guard let firstMonth = cal.date(from: cal.dateComponents([.year, .month], from: first)) else { return [] }
        let span = cal.dateComponents([.month], from: firstMonth, to: last).month ?? 0
        let count = isInfinite && sessionDates.isEmpty ? 3 : min(Self.maxMonths, span + 1)
        return (0..<max(1, count)).compactMap { cal.date(byAdding: .month, value: $0, to: firstMonth) }
    }

    private func spans(_ d: Date) -> Bool { d >= first && d <= last && !excluded.contains(d) }

    private func occurs(_ d: Date) -> Bool {
        guard spans(d) else { return false }
        let cal = calendar
        if !sessionDates.isEmpty { return sessionDates.contains { cal.isDate($0, inSameDayAs: d) } }
        let since = cal.dateComponents([.day], from: first, to: d).day ?? 0
        if let pattern, pattern.count == 35 { return pattern[since % 35] }
        if !weekdays.isEmpty, !weekdays.contains(cal.component(.weekday, from: d)) { return false }
        if repeatWeeks > 1, (since / 7) % repeatWeeks != 0 { return false }
        return true
    }

    var body: some View {
        let color = Color(hex: colorHex) ?? .accentColor
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 20) {
                ForEach(months, id: \.self) { month in
                    monthGrid(month, color: color)
                }
            }
            .padding(.vertical, 2)
        }
        .animation(Motion.screen, value: colorHex)
        .accessibilityElement(children: .contain)
    }

    private func monthGrid(_ month: Date, color: Color) -> some View {
        let cal = calendar
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("yMMM")
        let days = cal.range(of: .day, in: .month, for: month)?.count ?? 30
        let lead = (cal.component(.weekday, from: month) - cal.firstWeekday + 7) % 7
        let symbols = cal.veryShortStandaloneWeekdaySymbols
        let header = (0..<7).map { symbols[(cal.firstWeekday - 1 + $0) % 7] }
        let columns = Array(repeating: GridItem(.fixed(26), spacing: 2), count: 7)
        return VStack(alignment: .leading, spacing: 6) {
            Text(f.string(from: month))
                .font(.headline)
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(0..<7, id: \.self) { i in
                    Text(header[i]).font(.body).foregroundStyle(.secondary)
                }
                ForEach(0..<lead, id: \.self) { i in
                    Color.clear.frame(height: 26).id("lead-\(i)")
                }
                ForEach(0..<days, id: \.self) { i in
                    let date = cal.date(byAdding: .day, value: i, to: month) ?? month
                    let on = occurs(date)
                    let inRange = spans(date)
                    Text("\(i + 1)")
                        .font(.body.monospacedDigit())
                        .fontWeight(on ? .semibold : .regular)
                        .foregroundStyle(on ? Color.white : (inRange ? Color.primary : Color.secondary))
                        .frame(width: 26, height: 26)
                        .background(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(on ? color : (inRange ? color.opacity(0.18) : Color.clear))
                        )
                        .overlay {
                            if cal.isDateInToday(date) {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.6), lineWidth: 1.5)
                            }
                        }
                        .accessibilityLabel(Text(date.formatted(date: .long, time: .omitted)))
                        .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .frame(width: 26 * 7 + 2 * 6)
        }
    }
}

// MARK: - 장기 플랜 창

/// **'더 보기' ▸ 장기 플랜 (⌘3)** — 넉 달 요약 달력을 창으로 띄운다. 막대를 누르면 그 플랜을 고치고,
/// 날짜를 두 번 누르거나 '장기 플랜 추가'로 새로 적는다. 고치는 창은 이 창 위에 겹쳐 뜬다.
struct LongPlanSheet: View {
    let onClose: () -> Void

    @Query(sort: [SortDescriptor(\RainbowEvent.startDate)]) private var raw: [RainbowEvent]
    @AppStorage(WeekStartSetting.key) private var sundayFirst = false
    @State private var editing: RainbowEditContext?

    private var events: [RainbowEvent] { raw.filter { !$0.isRemoved } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("장기 플랜")
                    .font(.title2.bold())
                Spacer()
                Button {
                    editing = RainbowEditContext(event: nil, defaultStart: Calendar.current.startOfDay(for: Date()))
                } label: {
                    Label("장기 플랜 추가", systemImage: "plus")
                }
            }
            if events.isEmpty {
                Text("아직 장기 플랜이 없습니다. 프로젝트 기간 · 마감 · 격주 수업처럼 오래 이어지는 일을 적으면 여기에 쌓입니다.")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            ScrollView {
                LongPlanCalendarView(events: events,
                                     sundayFirst: sundayFirst,
                                     onOpen: { editing = RainbowEditContext(event: $0) },
                                     onAdd: { editing = RainbowEditContext(event: nil, defaultStart: $0) })
            }
            HStack {
                Spacer()
                Button("닫기") { onClose() }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(24)
        .frame(minWidth: 900, idealWidth: 960, minHeight: 620, idealHeight: 760)
        .sheet(item: $editing) { ctx in
            RainbowEventEditor(event: ctx.event, defaultStart: ctx.defaultStart, defaultEnd: ctx.defaultEnd) { editing = nil }
        }
    }
}
