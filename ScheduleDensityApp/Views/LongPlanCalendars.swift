//
//  LongPlanCalendars.swift
//  ScheduleDensityApp
//
//  **장기 플랜을 달력으로** — 맥 '무지개 공방'의 두 달력(→ macOS/WeekBlocks/LongPlanCalendarView.swift)을
//  아이폰 결로 옮긴 것이다 (사용자 의견, 2026-12-16: 맥의 UX 를 기준으로 iOS 도).
//
//  · PlanPreviewCalendar — 일정 추가 · 수정 화면 맨 위. 지금 고르는 값대로 하는 날은 진하게, 기간 안에서
//    쉬는 날은 옅게. 고치는 대로 바로 바뀐다. 저장 전의 값이라 Event.occursOn 과 같은 셈을 여기서 한 번 더 한다.
//  · LongPlanOverview — '⋯' ▸ 장기 플랜. 이번 달부터 넉 달을 달력으로 늘어놓고 플랜마다 기간만큼 색 막대.
//    막대를 누르면 그 플랜을 고친다.
//
//  글씨는 모두 .body 이상 (아이폰 규칙).
//

import SwiftUI
import LeeoKit

// MARK: - 고치는 플랜 하나

struct PlanPreviewCalendar: View {
    let start: Date
    let end: Date
    /// Calendar weekday (1=일 … 7=토). 비어 있으면 매일.
    let weekdays: Set<Int>
    let repeatWeeks: Int
    /// 5주 × 7일 패턴. 있으면 요일 · 반복 대신.
    let pattern: [Bool]?
    /// 회차가 있으면 그날들만.
    let sessionDates: [Date]
    let excluded: Set<Date>
    let color: Color

    private static let maxMonths = 6
    private static let cell: CGFloat = 34

    private var calendar: Calendar { Calendar.current }

    private var first: Date {
        if let s = sessionDates.min() { return calendar.startOfDay(for: s) }
        return calendar.startOfDay(for: start)
    }

    private var last: Date {
        if let s = sessionDates.max() { return calendar.startOfDay(for: s) }
        return calendar.startOfDay(for: max(end, start))
    }

    private var months: [Date] {
        guard let firstMonth = calendar.date(from: calendar.dateComponents([.year, .month], from: first)) else { return [] }
        let span = calendar.dateComponents([.month], from: firstMonth, to: last).month ?? 0
        return (0...min(Self.maxMonths - 1, max(0, span))).compactMap {
            calendar.date(byAdding: .month, value: $0, to: firstMonth)
        }
    }

    private func spans(_ d: Date) -> Bool {
        d >= first && d <= last && !excluded.contains(calendar.startOfDay(for: d))
    }

    private func occurs(_ d: Date) -> Bool {
        guard spans(d) else { return false }
        if !sessionDates.isEmpty { return sessionDates.contains { calendar.isDate($0, inSameDayAs: d) } }
        let since = calendar.dateComponents([.day], from: first, to: d).day ?? 0
        if let pattern, pattern.count == 35 { return pattern[since % 35] }
        if !weekdays.isEmpty, !weekdays.contains(calendar.component(.weekday, from: d)) { return false }
        if repeatWeeks > 1, (since / 7) % repeatWeeks != 0 { return false }
        return true
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 24) {
                ForEach(months, id: \.self) { month in
                    monthGrid(month)
                }
            }
            .padding(.vertical, 4)
            .padding(.horizontal, 2)
        }
        .animation(.snappy, value: months)
        .accessibilityElement(children: .contain)
    }

    private func monthGrid(_ month: Date) -> some View {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("yMMM")
        let days = calendar.range(of: .day, in: .month, for: month)?.count ?? 30
        let lead = (calendar.component(.weekday, from: month) - calendar.firstWeekday + 7) % 7
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let header = (0..<7).map { symbols[(calendar.firstWeekday - 1 + $0) % 7] }
        let columns = Array(repeating: GridItem(.fixed(Self.cell), spacing: 2), count: 7)
        return VStack(alignment: .leading, spacing: 6) {
            Text(f.string(from: month))
                .font(.headline)
            LazyVGrid(columns: columns, spacing: 2) {
                ForEach(0..<7, id: \.self) { i in
                    Text(header[i]).font(.body).foregroundStyle(.secondary)
                }
                ForEach(0..<lead, id: \.self) { i in
                    Color.clear.frame(height: Self.cell).id("lead-\(i)")
                }
                ForEach(0..<days, id: \.self) { i in
                    let date = calendar.date(byAdding: .day, value: i, to: month) ?? month
                    let on = occurs(date)
                    let inRange = spans(date)
                    Text("\(i + 1)")
                        .font(.body.monospacedDigit())
                        .fontWeight(on ? .semibold : .regular)
                        .minimumScaleFactor(0.8)
                        .lineLimit(1)
                        .foregroundStyle(on ? Color.white : (inRange ? Color.primary : Color.secondary))
                        .frame(width: Self.cell, height: Self.cell)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(on ? color : (inRange ? color.opacity(0.18) : Color.clear))
                        )
                        .overlay {
                            if calendar.isDateInToday(date) {
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(Color.primary.opacity(0.6), lineWidth: 1.5)
                            }
                        }
                        .accessibilityLabel(Text(date.formatted(date: .long, time: .omitted)))
                        .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .frame(width: Self.cell * 7 + 2 * 6)
        }
    }
}

// MARK: - 장기 플랜 한눈에

struct LongPlanOverview: View {
    @Bindable var viewModel: ScheduleViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var monthOffset = 0
    @State private var editing: Event?
    @State private var adding = false
    @State private var events: [Event] = []

    private static let monthCount = 4
    private static let maxLanes = 3
    private var calendar: Calendar { Calendar.current }

    private var firstMonth: Date {
        let this = calendar.date(from: calendar.dateComponents([.year, .month], from: Date())) ?? Date()
        return calendar.date(byAdding: .month, value: monthOffset, to: this) ?? this
    }

    private var months: [Date] {
        (0..<Self.monthCount).compactMap { calendar.date(byAdding: .month, value: $0, to: firstMonth) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if events.isEmpty {
                        Text("아직 장기 플랜이 없습니다. 프로젝트 기간 · 마감 · 격주 수업처럼 오래 이어지는 일을 적으면 여기에 쌓입니다.")
                            .font(.body)
                            .foregroundStyle(.secondary)
                    }
                    ForEach(months, id: \.self) { month in
                        OverviewMonth(month: month, calendar: calendar, events: events,
                                      maxLanes: Self.maxLanes) { editing = $0 }
                    }
                    HStack {
                        Button {
                            withAnimation(.snappy) { monthOffset -= Self.monthCount }
                        } label: {
                            Label("이전", systemImage: "chevron.backward")
                        }
                        Spacer()
                        Button {
                            withAnimation(.snappy) { monthOffset += Self.monthCount }
                        } label: {
                            Label("다음", systemImage: "chevron.forward")
                        }
                    }
                    .font(.body)
                }
                .padding()
            }
            .leeoDepth(editing != nil || adding)
            .navigationTitle("장기 플랜")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("닫기") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { adding = true } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("장기 플랜 추가")
                }
            }
            .sheet(item: $editing, onDismiss: reload) { event in
                AddEventView(viewModel: viewModel, eventToEdit: event)
            }
            .sheet(isPresented: $adding, onDismiss: reload) {
                AddEventView(viewModel: viewModel, initialDate: calendar.startOfDay(for: Date()))
            }
            .onAppear(perform: reload)
        }
    }

    /// 내가 적은 장기 플랜만 — 캘린더를 비춘 것(mirrorKey)은 장기 플랜이 아니다.
    private func reload() {
        events = viewModel.fetchEvents().filter { $0.mirrorKey == nil }
    }
}

private struct OverviewMonth: View {
    let month: Date
    let calendar: Calendar
    let events: [Event]
    let maxLanes: Int
    let onOpen: (Event) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.title3.weight(.semibold))
            HStack(spacing: 0) {
                ForEach(weekdaySymbols, id: \.self) { s in
                    Text(s).font(.body).foregroundStyle(.secondary).frame(maxWidth: .infinity)
                }
            }
            VStack(spacing: 0) {
                ForEach(weeks, id: \.self) { weekStart in
                    OverviewWeekRow(weekStart: weekStart, month: month, calendar: calendar,
                                    events: events, maxLanes: maxLanes, onOpen: onOpen)
                    Divider().opacity(0.5)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }

    private var title: String {
        let f = DateFormatter()
        f.setLocalizedDateFormatFromTemplate("yMMMM")
        return f.string(from: month)
    }

    private var weekdaySymbols: [String] {
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let first = calendar.firstWeekday - 1
        return Array(symbols[first...] + symbols[..<first])
    }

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

private struct OverviewWeekRow: View {
    let weekStart: Date
    let month: Date
    let calendar: Calendar
    let events: [Event]
    let maxLanes: Int
    let onOpen: (Event) -> Void

    private static let barHeight: CGFloat = 26
    private static let barSpacing: CGFloat = 3

    struct Bar: Identifiable {
        let event: Event
        let first: Int
        let last: Int
        let continuesBefore: Bool
        let continuesAfter: Bool
        var lane = 0
        var id: ObjectIdentifier { ObjectIdentifier(event) }
    }

    private var days: [Date] {
        (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: weekStart) }
    }

    private func inMonth(_ d: Date) -> Bool { calendar.isDate(d, equalTo: month, toGranularity: .month) }

    private var bars: [Bar] {
        let days = days
        var result: [Bar] = []
        for event in events {
            let hits = days.indices.filter { inMonth(days[$0]) && event.spansOn(date: days[$0]) }
            guard let first = hits.first, let last = hits.last else { continue }
            let before = calendar.date(byAdding: .day, value: -1, to: days[first]).map { event.spansOn(date: $0) } ?? false
            let after = calendar.date(byAdding: .day, value: 1, to: days[last]).map { event.spansOn(date: $0) } ?? false
            result.append(Bar(event: event, first: first, last: last, continuesBefore: before, continuesAfter: after))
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
            HStack(spacing: 0) {
                ForEach(days, id: \.self) { day in
                    dayNumber(day).frame(maxWidth: .infinity)
                }
            }
            GeometryReader { geo in
                let cell = geo.size.width / 7
                ZStack(alignment: .topLeading) {
                    ForEach(shown) { bar in
                        barView(bar)
                            .frame(width: cell * CGFloat(bar.last - bar.first + 1) - 4, height: Self.barHeight)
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
            }
        }
        .padding(.vertical, 6)
        .frame(minHeight: 48, alignment: .top)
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
                .background { if isToday { Capsule().fill(Color.accentColor) } }
        } else {
            Text(" ").font(.body).accessibilityHidden(true)
        }
    }

    private func barView(_ bar: Bar) -> some View {
        let color = Color(hex: bar.event.color) ?? .blue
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
        .accessibilityLabel(Text(bar.event.title))
    }
}
