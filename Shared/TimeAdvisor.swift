//
//  TimeAdvisor.swift
//  무지개 공방
//
//  **이런 일은 이때 하는 게 좋다** — 그리고 **이미 세운 것 중 옮기면 나은 것.**
//
//  두 가지를 본다:
//   · 어떤 일인가 (→ Shared/WorkKind.swift, 제목에서 짐작한다)
//   · 이 사람은 그런 일을 언제 끝냈나 (회고에서 찍은 달성 · 부분 달성 · 건너뜀)
//  기록이 넉넉하면 기록을 따르고, 모자라면 갈래의 일반적인 권고를 따른다. 둘 다 없으면 말하지 않는다.
//
//  ⚠️ **권할 뿐 옮기지 않는다.** 여기는 순수 함수만 있다 — 값을 받아 제안을 돌려줄 뿐,
//     블록을 고치는 것은 화면(→ BlockEditorView · ScheduleAdviceView)에서 사람이 누를 때다.
//     SwiftData 를 모르므로 단위 시험이 스토어 없이 돈다 (→ WeekBlocksTests.TimeAdvisorTests).
//

import Foundation

enum TimeAdvisor {

    // MARK: - 받는 값

    /// 지나간 블록 하나 — 어느 시간대에 세웠고 어떻게 끝났나.
    struct Past {
        let title: String
        let band: TimeBand
        let status: ReviewStatus
        /// 견줄 때 쓰는 제목과 갈래. **만들 때 한 번만** 셈한다 — 제안 하나마다 기록 전체의
        /// 제목을 다시 훑으면 블록이 수천 개인 사람의 창이 멈칫한다.
        let key: String
        let kind: WorkKind?

        init(title: String, band: TimeBand, status: ReviewStatus) {
            self.title = title
            self.band = band
            self.status = status
            self.key = TimeAdvisor.normalized(title)
            self.kind = WorkKind.of(title: title)
        }
    }

    /// 이번 주에 서 있는 블록 하나. `startHour < 0` 이면 시각을 안 정한 것이다.
    struct Item {
        let id: String
        let title: String
        var day: DayOfWeek
        var startHour: Double
        var band: TimeBand
        let duration: Double
        /// 옮기자고 하지 않는 것 — 캘린더에서 온 것 · 이미 회고한 것 · 이미 시작한 것. 자리는 차지한다.
        var locked: Bool = false

        var isTimed: Bool { startHour >= 0 }
        var interval: (Double, Double) { (startHour, min(24, startHour + duration)) }
    }

    // MARK: - 돌려주는 값

    enum Reason: Equatable {
        /// 이 사람의 기록 — 이 시간대에 세운 이런 일 `total`개 중 `done`개를 끝냈다.
        case habit(band: TimeBand, done: Int, total: Int)
        /// 이런 갈래의 일은 대개 이때가 좋다.
        case kind(WorkKind)
        /// 그다음으로 비어 있는 시간.
        case open
        /// 다른 블록과(이름이 없으면 루틴과) 시간이 겹친다.
        case overlap(with: String?)
        /// 그날이 꽉 찼다.
        case overloaded(DayOfWeek)
        /// 흩어진 빈 시간을 모은다 — 쓸 수 있는 빈 시간(한 시간 넘게 이어진 것)이 `gained`시간 늘어난다.
        case compact(gained: Double)

        var text: String {
            switch self {
            case .habit(let band, let done, let total):
                String(localized: "\(band.shortLabel)에 세운 이런 일 \(total)개 중 \(done)개를 끝냈습니다.")
            case .kind(let kind): kind.advice
            case .open: String(localized: "그다음으로 비어 있는 시간입니다.")
            case .overlap(let other):
                if let other { String(localized: "‘\(other)’와 시간이 겹칩니다.") }
                else { String(localized: "루틴 시간과 겹칩니다.") }
            case .overloaded(let day): String(localized: "\(day.longLabel)이 꽉 찼습니다. 여유 있는 날로 나눕니다.")
            case .compact(let gained):
                String(localized: "흩어진 빈 시간을 모읍니다. 쓸 수 있는 빈 시간이 \(TimeAdvisor.hoursText(gained)) 늘어납니다.")
            }
        }

        var systemImage: String {
            switch self {
            case .habit: "chart.bar.fill"
            case .kind: "sparkles"
            case .open: "clock"
            case .overlap: "rectangle.on.rectangle.angled"
            case .overloaded: "exclamationmark.triangle.fill"
            case .compact: "rectangle.compress.vertical"
            }
        }
    }

    /// 새 블록을(또는 고치는 블록을) 세울 만한 시각 하나.
    struct Advice: Identifiable, Equatable {
        let startHour: Double
        let band: TimeBand
        let reason: Reason
        var id: Double { startHour }
    }

    /// 이미 세운 블록을 옮기자는 제안 하나.
    struct Proposal: Identifiable, Equatable {
        /// 블록의 열쇠 (→ PlanBlock.dragToken).
        let id: String
        let title: String
        let duration: Double
        let fromDay: DayOfWeek
        /// 지금 시각. 시각을 안 정한 것이면 -1.
        let fromStart: Double
        let fromBand: TimeBand
        let toDay: DayOfWeek
        let toStart: Double
        let reason: Reason
    }

    // MARK: - 어느 시간대가 좋은가

    /// 이 제목의 일을 어느 시간대에 두면 좋은가.
    struct Preference {
        /// 좋은 차례. 심야는 이 사람이 실제로 심야에 잘 끝내 온 일일 때만 든다.
        let bands: [TimeBand]
        let kind: WorkKind?
        /// 기록이 가리키는 시간대.
        let habit: (band: TimeBand, done: Int, total: Int)?
        /// 기록상 잘 안 끝나는 시간대.
        let weakBands: Set<TimeBand>

        var hasGround: Bool { kind != nil || habit != nil }

        func reason(for band: TimeBand) -> Reason {
            if let habit, habit.band == band { return .habit(band: band, done: habit.done, total: habit.total) }
            if let kind, kind.preferredBands.first == band { return .kind(kind) }
            return .open
        }
    }

    /// 한 시간대의 기록을 믿으려면 이만큼은 있어야 한다. 한두 번은 우연이다.
    static let minimumSamples = 3
    /// 이만큼 끝냈으면 그 시간대가 맞는 것으로 본다.
    static let strongRate = 0.6
    /// 이보다 못 끝냈으면 그 시간대가 안 맞는 것으로 본다.
    static let weakRate = 0.4

    static func preference(title: String, history: [Past]) -> Preference {
        let kind = WorkKind.of(title: title)
        let key = normalized(title)

        // 같은 제목이거나 같은 갈래인 지난 일.
        var tally: [TimeBand: (done: Int, partial: Int, total: Int)] = [:]
        for past in history {
            let same = !key.isEmpty && past.key == key
            guard same || (kind != nil && past.kind == kind) else { continue }
            var t = tally[past.band] ?? (0, 0, 0)
            t.total += 1
            if past.status == .done { t.done += 1 }
            if past.status == .partial { t.partial += 1 }
            tally[past.band] = t
        }

        func rate(_ t: (done: Int, partial: Int, total: Int)) -> Double {
            (Double(t.done) + Double(t.partial) * 0.5) / Double(t.total)
        }
        let trusted = tally.filter { $0.value.total >= minimumSamples }
        let best = trusted
            .filter { rate($0.value) >= strongRate }
            .max { a, b in
                (rate(a.value), a.value.total, -order(a.key)) < (rate(b.value), b.value.total, -order(b.key))
            }
        let weak = Set(trusted.filter { rate($0.value) < weakRate }.map(\.key))

        var bands: [TimeBand] = []
        if let best { bands.append(best.key) }
        for band in (kind?.preferredBands ?? []) + [.morning, .afternoon, .evening] where !bands.contains(band) {
            bands.append(band)
        }
        // 잘 안 끝나던 시간대는 맨 뒤로 민다 — 빼지는 않는다, 거기밖에 자리가 없을 수 있다.
        bands = bands.filter { !weak.contains($0) } + bands.filter { weak.contains($0) }

        return Preference(bands: bands, kind: kind,
                          habit: best.map { ($0.key, $0.value.done, $0.value.total) },
                          weakBands: weak)
    }

    fileprivate static func normalized(_ title: String) -> String {
        title.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private static func order(_ band: TimeBand) -> Int {
        TimeBand.allCases.firstIndex(of: band) ?? 0
    }

    // MARK: - 빈 자리 찾기

    /// 시간대가 하루에서 차지하는 범위. 심야는 자정 전까지만 본다 — 자정 뒤는 다음 날의 일이다.
    static func range(of band: TimeBand) -> (Double, Double) {
        switch band {
        case .morning: (6, 12)
        case .afternoon: (12, 18)
        case .evening: (18, 23)
        case .night: (23, 24)
        }
    }

    /// 하루에서 `busy`를 뺀 빈 구간들.
    static func gaps(busy: [(Double, Double)]) -> [(Double, Double)] {
        var gaps: [(Double, Double)] = []
        var cursor = 0.0
        for (s, e) in busy.filter({ $0.1 > $0.0 }).sorted(by: { $0.0 < $1.0 }) {
            if s > cursor + 1e-6 { gaps.append((cursor, min(s, 24))) }
            cursor = max(cursor, e)
        }
        if cursor < 24 - 1e-6 { gaps.append((cursor, 24)) }
        return gaps
    }

    /// 이 시간대 안에서 시작해 `duration`이 통째로 들어가는 자리. 없으면 nil.
    /// 사람이 그 시간대에 실제로 일을 시작하는 때(→ TimeBand.defaultStartHour)에 가장 가까운 15분 눈금을 고른다.
    static func slot(in band: TimeBand, duration: Double, busy: [(Double, Double)],
                     notBefore: Double = 0) -> Double? {
        guard duration > 0, duration <= 24 else { return nil }
        let (bandStart, bandEnd) = range(of: band)
        var best: (distance: Double, start: Double)? = nil
        for (gapStart, gapEnd) in gaps(busy: busy) {
            let low = quarterUp(max(gapStart, bandStart, notBefore))
            let high = quarterDown(min(gapEnd - duration, bandEnd - 0.25))
            guard low <= high + 1e-6 else { continue }
            let start = min(max(band.defaultStartHour, low), high)
            let distance = abs(start - band.defaultStartHour)
            if best == nil || distance < best!.distance - 1e-6 { best = (distance, start) }
        }
        return best?.start
    }

    /// 시간대를 가리지 않고 `duration`이 들어가는 가장 이른 자리 (06시 이후).
    static func anySlot(duration: Double, busy: [(Double, Double)], notBefore: Double = 0) -> Double? {
        for band in [TimeBand.morning, .afternoon, .evening] {
            if let s = slot(in: band, duration: duration, busy: busy, notBefore: notBefore) { return s }
        }
        return nil
    }

    /// "1시간 30분" · "1 hr, 30 min" — 언어마다 맞는 꼴로.
    static func hoursText(_ hours: Double) -> String {
        Duration.seconds((hours * 3600).rounded())
            .formatted(.units(allowed: [.hours, .minutes], width: .abbreviated))
    }

    private static func quarterUp(_ h: Double) -> Double { (h * 4 - 1e-6).rounded(.up) / 4 }
    private static func quarterDown(_ h: Double) -> Double { (h * 4 + 1e-6).rounded(.down) / 4 }

    private static func overlaps(_ a: (Double, Double), _ b: (Double, Double)) -> Bool {
        a.0 < b.1 - 1e-6 && b.0 < a.1 - 1e-6
    }

    // MARK: - 이 일은 언제 하면 좋은가

    /// 이 제목 · 이 길이의 일을 이 날 어디에 세우면 좋은가. 좋은 차례로 `limit`개까지.
    ///
    /// 갈래도 모르고 기록도 없으면 빈 목록이다 — 근거 없이 "여기가 좋다"고 하지 않는다.
    static func advice(title: String, duration: Double, busy: [(Double, Double)], history: [Past],
                       notBefore: Double = 0, limit: Int = 3) -> [Advice] {
        let pref = preference(title: title, history: history)
        guard pref.hasGround else { return [] }
        var out: [Advice] = []
        for band in pref.bands {
            guard out.count < limit else { break }
            guard let start = slot(in: band, duration: duration, busy: busy, notBefore: notBefore) else { continue }
            out.append(Advice(startHour: start, band: band, reason: pref.reason(for: band)))
        }
        // 근거가 있는 것이 하나도 못 섰으면(그 시간대가 다 찼으면) 남은 것만으로는 권하지 않는다.
        guard out.contains(where: { $0.reason != .open }) else { return [] }
        return out
    }

    // MARK: - 이미 세운 것 중 옮기면 나은 것

    /// 하루가 이만큼 넘게 차면 꽉 찬 것으로 본다. 예상 못한 일 하나에 그날 전체가 밀린다 (아이폰의 목표선과 같다).
    static let fullLoad = 0.8

    /// 이보다 짧은 빈 틈은 쓰기 어렵다 — 일 하나 시작했다 끊기기 좋은 길이다 (→ 조각 모음).
    static let crumb = 1.0

    /// 이번 주에 세워 둔 것을 훑어 옮기면 나은 것을 고른다.
    ///
    /// 세 가지를 차례로 본다 — 급한 것부터:
    ///  1. **겹친 것** — 루틴이나 다른 블록과 시간이 겹친다.
    ///  2. **꽉 찬 날** — 깨어 있는 시간의 80%를 넘겼다. 여유 있는 날로 나눈다.
    ///  3. **안 맞는 시간** — 시각을 안 정했거나, 이런 일을 잘 못 끝내던 시간대에 서 있다.
    ///
    /// 앞의 제안이 받아들여졌다고 치고 다음 것을 셈하므로, 제안끼리 같은 자리를 다투지 않는다.
    ///
    /// - Parameters:
    ///   - items: 이번 주의 블록 (종일 · 루틴 안 일정은 빼고 넘긴다).
    ///   - fixedBusy: 요일마다 고정 루틴이 차지한 구간. 여기에 걸치면 겹친 것이고, 하루의 그릇에서도 빠진다.
    ///   - softBusy: 끼니처럼 겹쳐도 되는 구간. 겹쳤다고 하지는 않지만, 새 자리를 고를 때는 비킨다.
    ///   - openDays: 아직 오지 않은(오늘 포함) 요일, 가까운 날부터.
    ///   - today: 오늘이 이 주 안이면 그 요일과 지금 시각 — 지나간 시각으로는 옮기지 않는다.
    static func proposals(items: [Item], fixedBusy: [DayOfWeek: [(Double, Double)]],
                          softBusy: [DayOfWeek: [(Double, Double)]] = [:],
                          openDays: [DayOfWeek], today: (day: DayOfWeek, hour: Double)? = nil,
                          history: [Past], limit: Int = 8) -> [Proposal] {
        var state = items.filter { openDays.contains($0.day) }
        var out: [Proposal] = []
        var moved: Set<String> = []

        func notBefore(_ day: DayOfWeek) -> Double { today?.day == day ? (today?.hour ?? 0) : 0 }

        /// 그날 시각이 정해진 것들이 차지한 구간 (`excluding`은 빼고).
        func busy(on day: DayOfWeek, excluding id: String) -> [(Double, Double)] {
            (fixedBusy[day] ?? []) + (softBusy[day] ?? []) + state.filter { $0.day == day && $0.isTimed && $0.id != id }.map(\.interval)
        }

        /// 그날 깨어 있는 시간 가운데 얼마나 찼나.
        func load(on day: DayOfWeek, adding extra: Double = 0) -> Double {
            let fixed = (fixedBusy[day] ?? [])
            let capacity = gaps(busy: fixed).reduce(0) { $0 + ($1.1 - $1.0) }
            guard capacity > 0.25 else { return .infinity }
            return (state.filter { $0.day == day }.reduce(0) { $0 + $1.duration } + extra) / capacity
        }

        /// 이 날 이 일이 설 자리 — 좋은 시간대부터, 없으면 아무 빈 자리.
        func place(_ item: Item, on day: DayOfWeek, pref: Preference) -> Double? {
            let taken = busy(on: day, excluding: item.id)
            for band in pref.bands {
                if let s = slot(in: band, duration: item.duration, busy: taken, notBefore: notBefore(day)) { return s }
            }
            return anySlot(duration: item.duration, busy: taken, notBefore: notBefore(day))
        }

        func propose(_ index: Int, toDay: DayOfWeek, toStart: Double, reason: Reason) {
            let item = state[index]
            out.append(Proposal(id: item.id, title: item.title, duration: item.duration,
                                fromDay: item.day, fromStart: item.startHour, fromBand: item.band,
                                toDay: toDay, toStart: toStart, reason: reason))
            moved.insert(item.id)
            state[index].day = toDay
            state[index].startHour = toStart
            if toStart >= 0 { state[index].band = TimeBand.containing(toStart) }
        }

        // 1) 겹친 것. 뒤에 시작하는 쪽을 옮긴다 — 먼저 서 있던 것이 자리의 주인이다.
        let timedOrder = state.indices
            .filter { state[$0].isTimed }
            .sorted { (state[$0].day.rawValue, state[$0].startHour) < (state[$1].day.rawValue, state[$1].startHour) }
        for i in timedOrder where !state[i].locked && out.count < limit {
            let item = state[i]
            let clashesRoutine = (fixedBusy[item.day] ?? []).contains { overlaps($0, item.interval) }
            let earlier = state.first { other in
                other.id != item.id && other.day == item.day && other.isTimed
                    && overlaps(other.interval, item.interval)
                    && (other.locked || moved.contains(other.id) || other.startHour < item.startHour
                        || (other.startHour == item.startHour && other.id < item.id))
            }
            guard clashesRoutine || earlier != nil else { continue }
            let pref = preference(title: item.title, history: history)
            let reason = Reason.overlap(with: earlier?.title)
            let days = [item.day] + openDays.filter { $0 != item.day }
            for day in days {
                if let start = place(item, on: day, pref: pref) {
                    propose(i, toDay: day, toStart: start, reason: reason)
                    break
                }
            }
        }

        // 2) 꽉 찬 날. 시각을 안 정한 것부터, 짧은 것부터 여유 있는 날로 보낸다.
        for day in openDays where out.count < limit {
            var guardCount = 0
            while load(on: day) > fullLoad, guardCount < 2, out.count < limit {
                guardCount += 1
                let candidates = state.indices
                    .filter { state[$0].day == day && !state[$0].locked && !moved.contains(state[$0].id) }
                    .sorted { a, b in
                        (state[a].isTimed ? 1 : 0, state[a].duration) < (state[b].isTimed ? 1 : 0, state[b].duration)
                    }
                var done = false
                for i in candidates {
                    let item = state[i]
                    let targets = openDays
                        .filter { $0 != day && load(on: $0, adding: item.duration) <= fullLoad }
                        .sorted { load(on: $0) < load(on: $1) }
                    let pref = preference(title: item.title, history: history)
                    for target in targets {
                        guard let start = place(item, on: target, pref: pref) else { continue }
                        // 시각을 안 정해 둔 일은 옮겨서도 안 정한 채로 둔다 — 근거가 있을 때만 시각을 권한다.
                        propose(i, toDay: target, toStart: item.isTimed || pref.hasGround ? start : -1,
                                reason: .overloaded(day))
                        done = true
                        break
                    }
                    if done { break }
                }
                if !done { break }
            }
        }

        // 3) 흩어진 빈 시간 모으기 — **메모리 조각 모음(compaction)과 같은 셈.**
        //    하루를 메모리로 본다: 루틴 · 끼니 · 옮기지 않는 블록은 못 움직이는 칸, 계획 블록은 옮길 수 있는 칸,
        //    빈 시간은 남은 메모리다. 빈 시간이 30분 · 40분씩 흩어져 있으면 합은 넉넉해도 한 시간짜리 일 하나
        //    들어갈 자리가 없다 — 메모리의 외부 단편화와 같다.
        //    한 시간이 안 되는 틈(→ crumb)은 버려지는 시간으로 본다. 그보다 긴 빈 시간만 '쓸 수 있는 빈 시간'이다.
        //    옮길 수 있는 블록을 **가장 꼭 맞는 빈 구멍(best-fit)**에, 앞이나 뒤 일정에 **붙여서** 다시 놓아 본다.
        //    그래서 쓸 수 있는 빈 시간이 30분 이상 늘어나는 것만 — 그중 가장 많이 늘리는 것부터 — 권한다.
        //    틈이 없는 날의 블록은 그대로 둔다: 오후 두 시 일 하나를 아침으로 몰아도 쓸 수 있는 시간은 같다.
        //    한 번 옮기면 그다음 판에서 다시 셈한다 (하루에 세 번까지).
        /// 하루의 빈 구간 — 깨어 있는 때(06–23시) 안에서, 오늘이면 지금부터.
        func freeGaps(on day: DayOfWeek, busy: [(Double, Double)]) -> [(Double, Double)] {
            let low = max(6, notBefore(day)), high = 23.0
            return gaps(busy: busy).compactMap { g in
                let s = max(g.0, low), e = min(g.1, high)
                return e > s + 1e-6 ? (s, e) : nil
            }
        }

        /// 쓸 수 있는 빈 시간의 합 — 한 시간 넘게 이어진 빈 구간만 센다.
        func usable(_ gaps: [(Double, Double)]) -> Double {
            gaps.map { $0.1 - $0.0 }.filter { $0 >= crumb - 1e-6 }.reduce(0, +)
        }

        /// 이날 한 블록을 옮겨 쓸 수 있는 빈 시간을 가장 많이 늘리는 자리.
        func bestCompaction(on day: DayOfWeek) -> (index: Int, start: Double, gained: Double)? {
            let before = usable(freeGaps(on: day, busy: busy(on: day, excluding: "")))
            var best: (index: Int, start: Double, gained: Double, hole: Double, shift: Double)?
            for i in state.indices {
                let item = state[i]
                guard item.day == day, item.isTimed, !item.locked, !moved.contains(item.id),
                      item.startHour >= notBefore(day) else { continue }
                let pref = preference(title: item.title, history: history)
                let others = busy(on: day, excluding: item.id)
                for hole in freeGaps(on: day, busy: others) where hole.1 - hole.0 >= item.duration - 1e-6 {
                    // 구멍의 앞 끝에 붙이거나 뒤 끝에 붙인다 — 빈 시간을 쪼개는 한가운데에는 놓지 않는다.
                    for start in [quarterUp(hole.0), quarterDown(hole.1 - item.duration)] {
                        guard start >= hole.0 - 1e-6, start + item.duration <= hole.1 + 1e-6,
                              abs(start - item.startHour) > 0.01,
                              !pref.weakBands.contains(TimeBand.containing(start)) else { continue }
                        let after = usable(freeGaps(on: day, busy: others + [(start, start + item.duration)]))
                        let gained = after - before
                        guard gained >= 0.5 - 1e-6 else { continue }
                        let holeSize = hole.1 - hole.0
                        let shift = abs(start - item.startHour)
                        // 많이 늘리는 것 → 꼭 맞는 구멍(best-fit) → 조금 움직이는 것.
                        if let b = best {
                            let better = gained > b.gained + 1e-6
                                || (abs(gained - b.gained) < 1e-6
                                    && (holeSize < b.hole - 1e-6 || (abs(holeSize - b.hole) < 1e-6 && shift < b.shift)))
                            if !better { continue }
                        }
                        best = (i, start, gained, holeSize, shift)
                    }
                }
            }
            return best.map { ($0.index, $0.start, $0.gained) }
        }

        for day in openDays where out.count < limit {
            for _ in 0..<3 where out.count < limit {
                guard let best = bestCompaction(on: day) else { break }
                propose(best.index, toDay: day, toStart: best.start, reason: .compact(gained: best.gained))
            }
        }

        // 4) 안 맞는 시간.
        for i in state.indices where !state[i].locked && !moved.contains(state[i].id) && out.count < limit {
            let item = state[i]
            let pref = preference(title: item.title, history: history)
            guard pref.hasGround, let wanted = pref.bands.first else { continue }
            let taken = busy(on: item.day, excluding: item.id)

            if !item.isTimed {
                // 시각을 안 정한 일 — 이런 일이 잘 되는 때를 권한다.
                guard let start = slot(in: wanted, duration: item.duration, busy: taken,
                                       notBefore: notBefore(item.day)) else { continue }
                propose(i, toDay: item.day, toStart: start, reason: pref.reason(for: wanted))
                continue
            }

            let current = TimeBand.containing(item.startHour)
            guard current != wanted else { continue }
            // 지금 자리가 **나쁠 때만** 옮기자고 한다 — 잘 안 끝나던 시간대이거나, 심야이거나.
            // 그저 더 좋은 시간대가 있다는 것만으로 멀쩡한 계획을 흔들지 않는다.
            let badNow = pref.weakBands.contains(current) || (current == .night && pref.habit?.band != .night)
            guard badNow,
                  let start = slot(in: wanted, duration: item.duration, busy: taken,
                                   notBefore: notBefore(item.day)) else { continue }
            propose(i, toDay: item.day, toStart: start, reason: pref.reason(for: wanted))
        }

        return out
    }
}

// MARK: - 모델에서 값으로

extension TimeAdvisor.Past {
    /// 회고를 찍은 블록만 기록이 된다. 종일은 시간대가 없으니 뺀다.
    init?(_ block: PlanBlock) {
        guard let status = block.reviewStatus, !block.isAllDay else { return nil }
        self.init(title: block.title,
                  band: block.startHour >= 0 ? TimeBand.containing(block.startHour) : block.timeBand,
                  status: status)
    }
}
