//
//  HangingWorkList.swift
//  ScheduleDensityApp
//
//  무지개 위의 '걸려 있는 일' — 일 하나에 한 줄.
//
//  무지개 칸은 빈자리를 보이는 그림이라 칸 하나하나에 이름이 없다. 그것만으로는
//  "무엇이 언제부터 언제까지 나를 붙잡고 있는가"가 읽히지 않는다 (사용자 의견, 2026-12-14).
//  그래서 일마다 이름 · 끝나는 날 · 남은 시간과, 오늘부터 두 주의 막대를 따로 세운다.
//  막대의 말은 무지개와 같다 — 하는 날은 회색, 걸려만 있는 날은 빗금.
//

import SwiftUI

struct HangingWorkList: View {
    let events: [Event]
    let onOpen: (Event) -> Void

    /// 접어 두면 제목 줄 하나만 남는다. 무지개를 넓게 보고 싶은 사람을 위해.
    @AppStorage("hangingWorkCollapsed") private var collapsed = false
    @State private var showsAll = false

    /// 막대가 보여 주는 날 수 — 오늘부터 두 주.
    static let days = 14
    /// 펼치지 않았을 때 보이는 줄 수.
    private static let preview = 3

    private var today: Date { Calendar.current.startOfDay(for: Date()) }
    private var window: [Date] {
        (0..<Self.days).compactMap { Calendar.current.date(byAdding: .day, value: $0, to: today) }
    }

    /// 무지개에 그어 둔, 끝이 있는 일 중 오늘 이후로 걸려 있는 것. 끝이 급한 것부터.
    static func hanging(in events: [Event], today: Date = Calendar.current.startOfDay(for: Date())) -> [Event] {
        let horizon = Calendar.current.date(byAdding: .day, value: days - 1, to: today) ?? today
        return events
            .filter { $0.carriesSpan && $0.effectiveEndDate() >= today && $0.startDate <= horizon }
            .sorted { ($0.effectiveEndDate(), $0.startDate, $0.title) < ($1.effectiveEndDate(), $1.startDate, $1.title) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if !collapsed {
                let shown = showsAll ? events : Array(events.prefix(Self.preview))
                ForEach(shown, id: \.laneKey) { event in
                    row(event)
                }
                if events.count > Self.preview {
                    Button {
                        withAnimation(.snappy) { showsAll.toggle() }
                    } label: {
                        Text(showsAll ? String(localized: "접기")
                                      : String(localized: "\(events.count - Self.preview)개 더 보기"))
                            .font(.body)
                    }
                    .buttonStyle(.borderless)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground))
    }

    private var header: some View {
        Button {
            withAnimation(.snappy) { collapsed.toggle() }
        } label: {
            HStack {
                Text("걸려 있는 일")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(verbatim: "\(events.count)")
                    .font(.body)
                    .foregroundStyle(.secondary)
                Spacer()
                Image(systemName: "chevron.down")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(collapsed ? -90 : 0))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("걸려 있는 일 \(events.count)개"))
        .accessibilityValue(collapsed ? Text("접힘") : Text("펼침"))
    }

    private func row(_ event: Event) -> some View {
        Button { onOpen(event) } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(event.title)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer(minLength: 8)
                    Text(summary(event))
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .layoutPriority(1)
                }
                bar(event)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(event.title), \(summary(event))"))
        .accessibilityValue(event.occursOn(date: today) ? Text("오늘 하는 날") : Text(verbatim: ""))
        .accessibilityAddTraits(.isButton)
    }

    /// "12월 18일까지 · 남은 6시간" — 남은 시간은 오늘부터 끝날까지 하는 날의 합.
    private func summary(_ event: Event) -> String {
        let end = event.effectiveEndDate().formatted(.dateTime.month().day())
        let left = remainingHours(event)
        guard left > 0 else { return String(localized: "\(end)까지") }
        return String(localized: "\(end)까지 · 남은 \(Seat.hours(left))")
    }

    private func remainingHours(_ event: Event) -> Double {
        let cal = Calendar.current
        var day = max(today, cal.startOfDay(for: event.startDate))
        let end = cal.startOfDay(for: event.effectiveEndDate())
        var count = 0
        while day <= end {
            if event.occursOn(date: day) { count += 1 }
            guard let next = cal.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return Double(count) * event.hoursPerDay
    }

    /// 오늘부터 두 주. 하는 날은 회색, 걸려만 있는 날은 빗금, 상관없는 날은 비운다.
    /// 오늘 칸은 테두리로 짚는다 — 막대가 어디서 시작하는지 글 없이 읽히게.
    private func bar(_ event: Event) -> some View {
        HStack(spacing: 2) {
            ForEach(window, id: \.self) { day in
                let shape = RoundedRectangle(cornerRadius: 3)
                ZStack {
                    if event.occursOn(date: day) {
                        shape.fill(Seat.taken)
                    } else if event.spansOn(date: day) {
                        SeatHatch().clipShape(shape)
                    } else {
                        shape.fill(Color(.systemGray6))
                    }
                }
                .overlay {
                    if day == today {
                        shape.strokeBorder(Color.accentColor, lineWidth: 2)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 14)
            }
        }
        .accessibilityHidden(true)
    }
}
