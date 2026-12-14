//
//  VolumePlanner.swift
//  아이폰 · 맥이 함께 쓴다.
//
//  **새 할 일의 볼륨(걸리는 시간)을 받아, 언제부터 언제까지 하면 좋을지 한 가지를 권한다.**
//
//  규칙은 일부러 적다 — 틀린 제안은 제안이 없는 것보다 나쁘다.
//    1. 한 일에 하루 `maxPerDay`(2시간)까지만 쓴다. 6시간이면 하루 2시간씩 사흘.
//    2. 하루에 할 일에 쓸 수 있는 시간을 `dayCapacity`(8시간)로 보고, 이미 잡힌 시간을 뺀
//       자리가 그날 몫보다 넉넉한 **가장 이른 연속된 날들**을 고른다 (오늘부터 `searchDays`일).
//    3. 연속으로 안 되면, 자리가 남는 날만 골라 이른 순으로.
//    4. 그래도 없으면 가장 덜 찬 날들로 — 넘친다는 것은 그림(회색 칸)이 말한다.
//  오늘은 저녁(`lateHour`시) 전에만 시작일로 친다.
//
//  셈은 순수 함수다. 데이터베이스를 모르므로 이미 잡힌 시간은 부르는 쪽이 `used`로 준다.
//

import Foundation

/// 권하는 계획 하나.
struct VolumePlan: Equatable {
    /// 손대는 날들 (이른 순, 그날 0시).
    let days: [Date]
    /// 그날마다 쓰는 시간.
    let hoursPerDay: Double

    var start: Date { days.first ?? Date() }
    var end: Date { days.last ?? Date() }
    var total: Double { hoursPerDay * Double(days.count) }

    /// 무지개 줄의 '하는 날' 규칙으로. 다섯 주 안이면 35일 패턴에 그 날들만 켜고,
    /// 넘으면 그 요일들 (아이폰 Event · 맥 RainbowEvent 가 같은 꼴이다).
    func doingRule(calendar: Calendar = .current) -> (pattern: [Bool]?, weekdays: [Int]?) {
        let first = calendar.startOfDay(for: start)
        let offsets = days.compactMap { calendar.dateComponents([.day], from: first, to: calendar.startOfDay(for: $0)).day }
        if let last = offsets.max(), last < 35 {
            var pattern = [Bool](repeating: false, count: 35)
            for o in offsets where o >= 0 { pattern[o] = true }
            return (pattern, nil)
        }
        return (nil, Array(Set(days.map { calendar.component(.weekday, from: $0) })).sorted())
    }
}

enum VolumePlanner {
    /// 하루에 할 일에 쓸 수 있다고 보는 시간. 블록 그림의 칸 수이기도 하다.
    static let dayCapacity: Double = 8
    /// 한 일에 하루 쓰는 시간의 상한.
    static let maxPerDay: Double = 2
    /// 며칠 앞까지 찾는가.
    static let searchDays = 14
    /// 이 시각이 지나면 오늘은 시작일로 치지 않는다.
    static let lateHour = 18

    /// 이 볼륨이면 제안할 만한가. 금방 끝나는 일(1시간 미만)에는 묻지 않는다.
    static func suggests(volume: Double) -> Bool { volume >= 1 }

    /// - Parameters:
    ///   - volume: 걸리는 시간 전부.
    ///   - now: 지금. 오늘을 셀지와 찾기 시작하는 날을 정한다.
    ///   - used: 그날 이미 잡힌 시간 (그날 0시를 받는다).
    static func plan(volume: Double, now: Date = Date(), calendar: Calendar = .current,
                     used: (Date) -> Double) -> VolumePlan? {
        guard volume > 0 else { return nil }
        let count = max(1, Int((volume / maxPerDay).rounded(.up)))
        let perDay = quarter(volume / Double(count))

        let today = calendar.startOfDay(for: now)
        let firstOffset = calendar.component(.hour, from: now) < lateHour ? 0 : 1
        let window: [Date] = (firstOffset..<(firstOffset + searchDays)).compactMap {
            calendar.date(byAdding: .day, value: $0, to: today)
        }
        guard window.count >= count else { return nil }
        let free = window.map { max(0, dayCapacity - used($0)) }
        let fits = free.map { $0 + 1e-6 >= perDay }

        // 2. 이어진 날들
        for start in 0...(window.count - count) where fits[start..<(start + count)].allSatisfy({ $0 }) {
            return VolumePlan(days: Array(window[start..<(start + count)]), hoursPerDay: perDay)
        }
        // 3. 자리가 남는 날만, 이른 순
        let roomy = window.indices.filter { fits[$0] }
        if roomy.count >= count {
            return VolumePlan(days: roomy.prefix(count).map { window[$0] }, hoursPerDay: perDay)
        }
        // 4. 가장 덜 찬 날들
        let freest = window.indices.sorted { free[$0] > free[$1] || (free[$0] == free[$1] && $0 < $1) }
            .prefix(count).sorted()
        return VolumePlan(days: freest.map { window[$0] }, hoursPerDay: perDay)
    }

    /// 15분 단위로 올린다 — "1시간 7분" 같은 몫을 권하지 않는다.
    private static func quarter(_ hours: Double) -> Double {
        (hours * 4 - 1e-6).rounded(.up) / 4
    }
}

/// 새 할 일을 적은 뒤 고르는 볼륨 칩. 두 앱이 같은 값 · 같은 이름을 쓴다.
enum VolumeChoice: CaseIterable, Identifiable {
    case quick, halfHour, hour, twoHours, halfDay, day

    var id: Self { self }

    /// 걸리는 시간. 금방은 0 — 시간을 잡지 않는 '그냥 하면 되는 것'이다 (→ TodoTree.errandHours).
    var hours: Double {
        switch self {
        case .quick: 0
        case .halfHour: 0.5
        case .hour: 1
        case .twoHours: 2
        case .halfDay: 4
        case .day: 8
        }
    }

    var label: String {
        switch self {
        case .quick: String(localized: "금방")
        case .halfHour: formatDuration(0.5)
        case .hour: formatDuration(1)
        case .twoHours: formatDuration(2)
        case .halfDay: String(localized: "반나절")
        case .day: String(localized: "하루 종일")
        }
    }
}
