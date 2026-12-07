//
//  SeatPlanView.swift
//  ScheduleDensityApp
//
//  여유 있는 날 쓰기: "목요일에 무엇을 할까요?"
//  그날 줄과, 시간을 떼어 둬야 하는 일(덩어리)이 마감 가까운 순으로 선다.
//  그날 빈 시간에 안 들어가는 일은 흐리게 "시간이 모자라요". 고를 것은 줄마다 "놓기" 하나.
//  놓으면 그날에 그 일이 서고 빈 시간이 준다 (→ SeatPlacement).
//

import SwiftUI
import SwiftData

struct SeatPlanView: View {
    @Bindable var viewModel: ScheduleViewModel
    /// 처음 여는 날.
    let initialDay: Date
    /// 할 일 화면의 '날 정하기'로 왔으면 그 일 하나만 놓고, 날을 바꿔 가며 본다.
    var focusToken: String? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var day: Date
    @State private var board = SeatBoard.empty
    @State private var candidates: [Candidate] = []

    init(viewModel: ScheduleViewModel, initialDay: Date, focusToken: String? = nil) {
        self.viewModel = viewModel
        self.initialDay = initialDay
        self.focusToken = focusToken
        _day = State(initialValue: Calendar.current.startOfDay(for: initialDay))
    }

    /// 놓을 수 있는 일 하나.
    struct Candidate: Identifiable {
        let item: BacklogItem
        let title: String
        let parentTitle: String?
        let hours: Double
        let deadline: Date?
        let placed: [Date]
        var id: String { item.dragToken }
    }

    private var today: Date { Calendar.current.startOfDay(for: Date()) }
    private var seatDay: SeatDay? { board.days.first { $0.date == day } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: "\(Seat.monthDay(day)) \(Seat.shortWeekday(day)) · " + String(localized: "빈 시간 \(slackText)"))
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(Seat.sub)
                        Text("\(day == today ? String(localized: "오늘") : Seat.weekday(day))에 무엇을 할까요?")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(Seat.ink)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityAddTraits(.isHeader)
                    }

                    if focusToken != nil { dayPicker }

                    if let seatDay {
                        SeatGridView(board: SeatBoard(days: [seatDay]))
                            .allowsHitTesting(false)
                        if let reason = seatDay.overload {
                            Label(SeatWording.overload(reason), systemImage: "exclamationmark.triangle.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Seat.ink)
                        }
                    }

                    VStack(alignment: .leading, spacing: 0) {
                        SeatCaption(String(localized: "마감이 가까운 순"))
                            .padding(.bottom, 6)
                        if shown.isEmpty {
                            Text("시간을 떼어 둘 일이 없어요")
                                .font(.subheadline)
                                .foregroundStyle(Seat.sub)
                                .padding(.vertical, 14)
                        }
                        ForEach(Array(shown.enumerated()), id: \.element.id) { index, candidate in
                            row(candidate, first: index == 0)
                        }
                    }

                    Text("놓으면 그날 빈 시간이 줄고, 그날 할 일 맨 위에 서요.")
                        .font(.footnote)
                        .foregroundStyle(Seat.sub)
                        .fixedSize(horizontal: false, vertical: true)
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
            .task { reload() }
        }
        .presentationDragIndicator(.visible)
    }

    private var slackText: String {
        guard let seatDay, seatDay.slackHours > 0 else { return String(localized: "없음") }
        return Seat.hours(seatDay.slackHours)
    }

    /// 그날에 놓을 수 있는 것만. 한 일만 보러 왔으면 그 일만.
    private var shown: [Candidate] {
        candidates.filter { candidate in
            if let focusToken, candidate.id != focusToken { return false }
            if let deadline = candidate.deadline, deadline < day, !candidate.placed.contains(day) { return false }
            return candidate.placed.contains(day) || TodoEventBridge.shared.canPlace(candidate.item, on: day)
        }
    }

    // MARK: 날 고르기 (한 일의 날을 정할 때)

    private var dayPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(board.days) { option in
                    Button { withAnimation { day = option.date } } label: {
                        VStack(spacing: 2) {
                            Text(option.date == today ? String(localized: "오늘") : Seat.shortWeekday(option.date))
                                .font(.footnote.weight(.bold))
                            Text(option.slackHours > 0 ? Seat.hours(option.slackHours) : String(localized: "없음"))
                                .font(.caption2)
                        }
                        .foregroundStyle(option.date == day ? Seat.bg : Seat.ink)
                        .padding(.horizontal, 10)
                        .frame(minWidth: 52, minHeight: 44)
                        .background(option.date == day ? Seat.ink : Seat.card, in: RoundedRectangle(cornerRadius: Seat.corner))
                        .overlay {
                            RoundedRectangle(cornerRadius: Seat.corner).strokeBorder(Seat.line, lineWidth: option.date == day ? 0 : 1)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(SeatGridView.sentence(for: option, today: today))
                    .accessibilityAddTraits(option.date == day ? .isSelected : [])
                }
            }
        }
    }

    // MARK: 줄

    private func fits(_ candidate: Candidate, on seatDay: SeatDay) -> Bool {
        guard candidate.hours <= seatDay.slackHours else { return false }
        // 이미 그날 걸려 있는 일이면 자리를 새로 쓰지 않는다.
        let holdsAlready = (candidate.deadline != nil) && TodoEventBridge.shared.period(for: candidate.item)
            .map { $0.start <= seatDay.date && $0.end >= seatDay.date } == true
        return holdsAlready || seatDay.openSeats > 0
    }

    /// 여기에 안 들어갈 때, 7일 안에서 들어가는 가장 가까운 다른 날.
    private func otherDay(for candidate: Candidate) -> SeatDay? {
        board.days.first { option in
            option.date != day
                && (candidate.deadline.map { option.date <= $0 } ?? true)
                && fits(candidate, on: option)
                && TodoEventBridge.shared.canPlace(candidate.item, on: option.date)
        }
    }

    @ViewBuilder
    private func row(_ candidate: Candidate, first: Bool) -> some View {
        let placedHere = candidate.placed.contains(day)
        let fitsHere = seatDay.map { fits(candidate, on: $0) } ?? false
        let dimmed = !placedHere && !fitsHere
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(candidate.title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Seat.ink)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle(candidate))
                        .font(.footnote)
                        .foregroundStyle(Seat.sub)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(formatDuration(candidate.hours))
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Seat.sub)
                if placedHere {
                    actionButton(String(localized: "거두기"), filled: false) {
                        Task {
                            await TodoEventBridge.shared.takeBack(candidate.item, from: day)
                            reload()
                        }
                    }
                } else if fitsHere {
                    actionButton(String(localized: "놓기"), filled: first) {
                        TodoEventBridge.shared.place(candidate.item, on: day, hours: candidate.hours)
                        reload()
                    }
                } else {
                    Text("시간이 모자라요")
                        .font(.footnote)
                        .foregroundStyle(Seat.sub)
                }
            }
            .opacity(dimmed ? 0.6 : 1)
            .accessibilityElement(children: .combine)

            // 제안: 여기에는 안 들어가지만 가까운 다른 날에는 들어갈 때만.
            if dimmed, let other = otherDay(for: candidate) {
                let name = other.date == today ? String(localized: "오늘") : Seat.weekday(other.date)
                HStack(spacing: 10) {
                    Text(verbatim: "\(Seat.monthDay(other.date)) \(Seat.shortWeekday(other.date)) · " + String(localized: "빈 시간 \(Seat.hours(other.slackHours))"))
                        .font(.footnote)
                        .foregroundStyle(Seat.sub)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    actionButton(String(localized: "\(name)에 놓기"), filled: false) {
                        TodoEventBridge.shared.place(candidate.item, on: other.date, hours: candidate.hours)
                        reload()
                    }
                }
            }
        }
        .padding(.vertical, 12)
        .overlay(alignment: .top) { Seat.line.frame(height: 1) }
    }

    private func actionButton(_ title: String, filled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(filled ? Seat.bg : Seat.ink)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(filled ? Seat.ink : Color.clear, in: RoundedRectangle(cornerRadius: Seat.corner))
                .overlay {
                    RoundedRectangle(cornerRadius: Seat.corner).strokeBorder(Seat.ink, lineWidth: filled ? 0 : 1.5)
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func subtitle(_ candidate: Candidate) -> String {
        let due = candidate.deadline.map { String(localized: "\(Seat.monthDay($0))까지") } ?? String(localized: "날짜 없음")
        if let parent = candidate.parentTitle { return "\(parent) · \(due)" }
        return due
    }

    // MARK: 읽기

    private func reload() {
        board = viewModel.seatBoard().board
        candidates = Self.candidates(today: today)
    }

    /// 시간을 떼어 둬야 하는 일(덩어리)들, 마감 가까운 순. 조각과 끝낸 일은 빠진다.
    @MainActor
    static func candidates(today: Date) -> [Candidate] {
        let bridge = TodoEventBridge.shared
        guard let context = bridge.todoContainer?.mainContext else { return [] }
        let all = (try? context.fetch(FetchDescriptor<BacklogItem>(
            sortBy: [SortDescriptor(\.sortIndex), SortDescriptor(\.createdAt)]))) ?? []
        let tree = TodoTree(all.filter(TodoSharing.isVisible))
        let periods = bridge.periodsByToken()
        let placed = bridge.placedDaysByToken(today: today)
        return tree.roots
            .filter { !$0.isCompleted }
            .compactMap { root -> Candidate? in
                let step = tree.currentStep(of: root) ?? root
                let advice = TodoSplitAdvisor.advice(title: step.title, durationHours: step.durationHours,
                                                     pick: step.fragmentPick)
                guard !advice.isFragment, tree.markedStep(of: root) == nil else { return nil }
                return Candidate(item: root,
                                 title: step.title,
                                 parentTitle: step === root ? nil : root.title,
                                 hours: max(0.5, step.durationHours),
                                 deadline: periods[root.dragToken].map { Calendar.current.startOfDay(for: $0.end) },
                                 placed: placed[root.dragToken] ?? [])
            }
            .enumerated()
            .sorted { a, b in
                let l = a.element.deadline ?? .distantFuture, r = b.element.deadline ?? .distantFuture
                return l != r ? l < r : a.offset < b.offset
            }
            .map(\.element)
    }
}
