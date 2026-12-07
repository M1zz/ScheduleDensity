//
//  SeatEventSheet.swift
//  ScheduleDensityApp
//
//  무지개의 회색 기둥(찬 자리)을 누르면 뜨는 시트: 그 자리를 무엇이 차지하고 있는가.
//  이름, 기간, 하는 날과 걸려 있는 날, 하루 시간, 어디서 온 것인지.
//  여기서 고치기 · 지우기 · 단계 쪼개기로 간다 (기존 편집 화면을 그대로 연다).
//  캘린더와 맥에서 비춰 온 것은 읽기만 한다. 앱은 캘린더에 쓰지 않는다.
//

import SwiftUI

extension Event {
    /// 어디서 온 줄인가.
    enum SeatSource {
        /// 이 앱에 적은 일정. 고치고 지울 수 있다.
        case own
        /// 고른 캘린더를 비춘 것 (→ CalendarMirror). 읽기만.
        case calendar
        /// 맥 '무지개 공방'의 계획을 비춘 것 (→ WeekBlocksStore). 읽기만.
        case macPlan
        /// 기간 없는 할 일을 오늘 칸에 묶은 것 (→ TodoRainbowBundle).
        case todoBundle
    }

    var seatSource: SeatSource {
        guard let mirrorKey else { return .own }
        if mirrorKey.hasPrefix(TodoRainbowBundle.keyPrefix) { return .todoBundle }
        if mirrorKey.hasPrefix(CalendarMirror.keyPrefix) { return .calendar }
        return .macPlan
    }

    /// 기간 안에서 하는 날과 걸려 있는 날의 수.
    func seatDayCounts(fillsSpan: Bool) -> (doing: Int, held: Int) {
        let calendar = Calendar.current
        var doing = 0, held = 0
        var date = startDate
        let end = effectiveEndDate()
        while date <= end {
            if occursOn(date: date) { doing += 1 } else if fillsSpan, spansOn(date: date) { held += 1 }
            guard let next = calendar.date(byAdding: .day, value: 1, to: date) else { break }
            date = next
        }
        return (doing, held)
    }
}

struct SeatEventSheet: View {
    let event: Event
    @Bindable var viewModel: ScheduleViewModel
    /// 고치러 간다 (시트를 닫은 뒤 편집 화면이 뜬다).
    let onEdit: () -> Void
    /// 할 일로 가져가 단계를 적으러 간다.
    let onSplit: () -> Void
    /// 할 일 묶음이면 할 일 탭으로.
    let onOpenTodos: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var deletionRequest: EventDeletionRequest?
    @State private var hasLinkedTodo = false

    private var source: Event.SeatSource { event.seatSource }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Seat.taken)
                            .frame(width: 8, height: 26)
                            .accessibilityHidden(true)
                        Text(event.title)
                            .font(.title2.weight(.bold))
                            .foregroundStyle(Seat.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityAddTraits(.isHeader)

                    VStack(spacing: 0) {
                        row(String(localized: "기간"), period)
                        if source != .todoBundle {
                            let counts = event.seatDayCounts(fillsSpan: viewModel.fillSpanToEndDate)
                            row(String(localized: "하는 날"), String(localized: "\(counts.doing)일"), mark: .doing)
                            if counts.held > 0 {
                                row(String(localized: "걸려 있는 날"), String(localized: "\(counts.held)일"), mark: .held)
                            }
                        }
                        row(String(localized: "하루 시간"), formatDuration(event.hoursPerDay), last: sourceText == nil)
                        if let sourceText {
                            row(sourceText, "", last: true)
                        }
                    }
                    .background(Seat.card, in: RoundedRectangle(cornerRadius: 8))

                    if source == .calendar {
                        Text("읽기만 합니다. 캘린더에는 아무것도 쓰지 않습니다.")
                            .font(.footnote)
                            .foregroundStyle(Seat.sub)
                    }

                    actions
                }
                .padding(16)
            }
            .background(Seat.bg.ignoresSafeArea())
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("닫기") { dismiss() }.tint(Seat.ink)
                }
            }
            .confirmsEventDeletion($deletionRequest)
            .task { hasLinkedTodo = TodoEventBridge.shared.linkedTodo(for: event) != nil }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    // MARK: 줄

    private var period: String {
        let start = event.startDate.formatted(template: "yMd")
        if event.isInfinite { return String(localized: "\(start) ~ 무기한") }
        if event.startDate == event.endDate { return start }
        return "\(start) ~ \(event.endDate.formatted(template: "yMd"))"
    }

    private var sourceText: String? {
        switch source {
        case .own, .todoBundle: return nil
        case .calendar: return String(localized: "캘린더에서 가져옴")
        case .macPlan: return String(localized: "맥에서 내려온 계획")
        }
    }

    private enum Mark { case doing, held }

    private func row(_ label: String, _ value: String, mark: Mark? = nil, last: Bool = false) -> some View {
        HStack(spacing: 8) {
            if let mark {
                Group {
                    if mark == .doing { Seat.taken } else { SeatHatch() }
                }
                .frame(width: 14, height: 14)
                .clipShape(RoundedRectangle(cornerRadius: 3))
                .accessibilityHidden(true)
            }
            Text(label).foregroundStyle(Seat.sub)
            Spacer(minLength: 12)
            Text(value)
                .fontWeight(.medium)
                .foregroundStyle(Seat.ink)
                .multilineTextAlignment(.trailing)
        }
        .font(.subheadline)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) {
            if !last { Seat.line.frame(height: 1).padding(.leading, 14) }
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: 단추

    @ViewBuilder
    private var actions: some View {
        switch source {
        case .own:
            VStack(spacing: 10) {
                Button(action: onEdit) {
                    Label("수정", systemImage: "pencil")
                }
                .buttonStyle(SeatPrimaryButtonStyle())

                Button(action: onSplit) {
                    Label(hasLinkedTodo ? "단계 보기" : "쪼개기", systemImage: "arrow.triangle.branch")
                        .font(.headline)
                        .foregroundStyle(Seat.ink)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .overlay { RoundedRectangle(cornerRadius: 8).strokeBorder(Seat.ink, lineWidth: 1.5) }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button(role: .destructive, action: askToDelete) {
                    Label("삭제", systemImage: "trash")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(Rectangle())
                }
            }
        case .todoBundle:
            Button(action: onOpenTodos) {
                Label("할 일", systemImage: "checklist")
            }
            .buttonStyle(SeatPrimaryButtonStyle())
        case .calendar, .macPlan:
            EmptyView()
        }
    }

    private func askToDelete() {
        deletionRequest = EventDeletionRequest(
            title: String(localized: "'\(event.title)' 삭제"),
            plan: viewModel.deletionPlan(for: event)
        ) {
            let result = await viewModel.deleteEvent(event)
            if case .success = result { dismiss() }
            return result
        }
    }
}
