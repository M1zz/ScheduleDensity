//
//  SeatGridView.swift
//  ScheduleDensityApp
//
//  7일 × 일곱 자리 그림. 빈자리는 그 세로줄의 무지개색, 찬 자리는 회색 기둥.
//  누르는 자리는 칸 전체다 (가는 기둥도 칸 크기만큼 눌린다).
//

import SwiftUI

struct SeatGridView: View {
    let board: SeatBoard
    /// 자리 열쇠로 일정 이름을 찾는다 (VoiceOver 동작 이름).
    var title: (String) -> String? = { _ in nil }
    var onEvent: (String) -> Void = { _ in }
    var onOpenSeat: (SeatDay) -> Void = { _ in }
    var onLongPressOpenSeat: (SeatDay) -> Void = { _ in }
    var onDay: (SeatDay) -> Void = { _ in }

    @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 34
    @ScaledMetric(relativeTo: .caption) private var dayWidth: CGFloat = 46
    @ScaledMetric(relativeTo: .caption) private var hoursWidth: CGFloat = 62
    private let gapX: CGFloat = 5
    private let gapY: CGFloat = 8

    private var freest: Date? { board.freestDay?.date }
    private var today: Date { Calendar.current.startOfDay(for: Date()) }

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            labels
            seats
            hours
        }
        .frame(height: totalHeight)
        // 줄마다 한 문장으로 읽는다. 그림 조각은 가리고, 줄 하나가 동작을 다 든다.
        .accessibilityElement(children: .ignore)
        .accessibilityRepresentation { accessibleRows }
    }

    private var totalHeight: CGFloat {
        CGFloat(board.days.count) * rowHeight + CGFloat(max(0, board.days.count - 1)) * gapY
    }

    private func y(_ row: Int) -> CGFloat { CGFloat(row) * (rowHeight + gapY) }

    // MARK: 왼쪽: 날

    private var labels: some View {
        VStack(alignment: .leading, spacing: gapY) {
            ForEach(board.days) { day in
                Button { onDay(day) } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(day.date == today ? String(localized: "오늘") : Seat.shortWeekday(day.date))
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(Seat.ink)
                        Text(Seat.monthDay(day.date))
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(Seat.sub)
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: dayWidth, height: rowHeight, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: 오른쪽: 빈 시간

    private var hours: some View {
        VStack(alignment: .trailing, spacing: gapY) {
            ForEach(board.days) { day in
                HStack(spacing: 3) {
                    if day.overload != nil {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.caption2)
                            .foregroundStyle(Seat.ink)
                    }
                    if day.overflow > 0 {
                        Text(verbatim: "+\(day.overflow)")
                            .font(.caption2.weight(.bold).monospacedDigit())
                            .foregroundStyle(Seat.ink)
                    }
                    Text(day.slackHours > 0 ? Seat.hours(day.slackHours) : String(localized: "없음"))
                        .font(.footnote.weight(day.date == freest ? .heavy : .medium))
                        .foregroundStyle(day.slackHours > 0 ? Seat.ink : Seat.sub)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .frame(width: hoursWidth, height: rowHeight, alignment: .trailing)
            }
        }
    }

    // MARK: 가운데: 자리

    private var seats: some View {
        GeometryReader { proxy in
            let count = CGFloat(SeatLoad.seatCount)
            let cell = max(8, (proxy.size.width - gapX * (count - 1)) / count)
            let x: (Int) -> CGFloat = { CGFloat($0) * (cell + gapX) }

            ZStack(alignment: .topLeading) {
                // 빈 날이 이어지면 그 사이를 같은 색 가는 줄로 잇는다.
                ForEach(board.openRuns) { run in
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Seat.open(run.column))
                        .frame(width: 4, height: y(run.lastRow) + rowHeight - y(run.firstRow))
                        .offset(x: x(run.column) + cell / 2 - 2, y: y(run.firstRow))
                }
                // 빈자리.
                ForEach(Array(board.days.enumerated()), id: \.element.id) { row, day in
                    ForEach(0..<SeatLoad.seatCount, id: \.self) { column in
                        if day.seats[column] == .empty {
                            RoundedRectangle(cornerRadius: Seat.corner)
                                .fill(Seat.open(column))
                                .frame(width: cell, height: rowHeight)
                                .contentShape(Rectangle())
                                .onTapGesture { onOpenSeat(day) }
                                .onLongPressGesture(minimumDuration: 0.45) { onLongPressOpenSeat(day) }
                                .offset(x: x(column), y: y(row))
                        }
                    }
                }
                // 찬 자리: 한 일이 한 기둥. 빗금 바탕 위에 하는 날만 짙게.
                ForEach(board.pillars) { pillar in
                    Button { onEvent(pillar.key) } label: {
                        VStack(spacing: gapY) {
                            ForEach(Array(pillar.doing.enumerated()), id: \.offset) { _, doing in
                                RoundedRectangle(cornerRadius: Seat.corner)
                                    .fill(doing ? Seat.taken : Color.clear)
                                    .frame(height: rowHeight)
                            }
                        }
                        .background { SeatHatch() }
                        .clipShape(RoundedRectangle(cornerRadius: Seat.corner))
                        .frame(width: cell)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .offset(x: x(pillar.column), y: y(pillar.firstRow))
                }
            }
        }
    }

    // MARK: VoiceOver

    private var accessibleRows: some View {
        VStack(spacing: 0) {
            ForEach(board.days) { day in
                Button { onOpenSeat(day) } label: { Text(SeatGridView.sentence(for: day, today: today)) }
                    .accessibilityHint(Text("\(Seat.weekday(day.date))에 무엇을 할까요?"))
                    .accessibilityActions {
                        Button(String(localized: "하루")) { onDay(day) }
                        ForEach(Array(Set(day.seats.compactMap(\.key))).sorted(), id: \.self) { key in
                            if let name = title(key) {
                                Button(name) { onEvent(key) }
                            }
                        }
                    }
            }
        }
    }

    /// "목요일, 붙잡는 일 2개, 빈 시간 5시간" 한 문장.
    static func sentence(for day: SeatDay, today: Date) -> String {
        let name = day.date == today ? String(localized: "오늘") : Seat.weekday(day.date)
        let slack = day.slackHours > 0 ? Seat.hours(day.slackHours) : String(localized: "없음")
        var text = String(localized: "\(name), 붙잡는 일 \(day.claims)개, 빈 시간 \(slack)")
        if let reason = day.overload {
            text += ". " + SeatWording.overload(reason)
        }
        return text
    }
}

/// 넘침을 말하는 문장. 사실만 말한다.
enum SeatWording {
    static func overload(_ reason: SeatLoad.Reason) -> String {
        switch reason {
        case .seats: return String(localized: "이 날은 일곱 자리가 다 찼어요")
        case .hours: return String(localized: "이 날은 빈 시간이 없어요")
        }
    }
}

/// 그림 읽는 법 한 줄.
struct SeatLegend: View {
    var body: some View {
        HStack(spacing: 12) {
            item(String(localized: "빈자리")) {
                HStack(spacing: 1) {
                    ForEach(0..<SeatLoad.seatCount, id: \.self) { Seat.open($0).frame(width: 4) }
                }
            }
            item(String(localized: "하는 날")) { Seat.taken }
            item(String(localized: "걸려 있는 날")) { SeatHatch() }
            Spacer(minLength: 0)
        }
        .font(.caption)
        .foregroundStyle(Seat.sub)
        .accessibilityElement(children: .combine)
    }

    private func item<Mark: View>(_ text: String, @ViewBuilder mark: () -> Mark) -> some View {
        HStack(spacing: 5) {
            mark()
                .frame(width: 16, height: 16)
                .clipShape(RoundedRectangle(cornerRadius: 3))
            Text(text).lineLimit(1).minimumScaleFactor(0.7)
        }
    }
}
