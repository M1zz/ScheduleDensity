//
//  WorkKind.swift
//  욕망의 무지개 · 무지개 공방 (두 앱이 이 파일 하나를 쓴다 — Shared/)
//
//  **어떤 일인가** — 제목에서 짐작한다.
//
//  "이런 일은 이때 하는 게 좋다"를 말하려면 먼저 이런 일이 무엇인지 알아야 한다.
//  모델에 갈래 칸을 더하지 않는다 — 칸을 늘리면 CloudKit 스키마가 늘고, 사람이 블록을
//  세울 때마다 갈래를 골라야 한다. 제목에 이미 적혀 있는 말로 짐작하고, 모르면 모른다고 한다
//  (→ `of(title:)` 가 nil). 틀린 짐작으로 권하는 것보다 아무 말도 안 하는 편이 낫다.
//

import Foundation

enum WorkKind: String, CaseIterable, Identifiable {
    /// 깊이 생각하는 일 — 개발 · 분석 · 보고서.
    case focus
    /// 새로 배우는 일 — 공부 · 강의 · 시험.
    case study
    /// 만드는 일 — 글 · 디자인 · 기획.
    case creative
    /// 가볍게 처리하는 일 — 메일 · 정산 · 예약.
    case admin
    /// 사람 만나는 일 — 회의 · 통화 · 약속.
    case people
    /// 몸 쓰는 일 — 운동.
    case exercise
    /// 볼일과 집안일 — 장보기 · 청소 · 병원.
    case errand

    var id: String { rawValue }

    /// 이런 일을 두기 좋은 시간대, 좋은 차례로. 심야는 어느 일에도 권하지 않는다.
    var preferredBands: [TimeBand] {
        switch self {
        case .focus: [.morning, .afternoon, .evening]
        case .study: [.morning, .evening, .afternoon]
        case .creative: [.morning, .evening, .afternoon]
        case .admin: [.afternoon, .evening, .morning]
        case .people: [.afternoon, .morning, .evening]
        case .exercise: [.evening, .morning, .afternoon]
        case .errand: [.afternoon, .evening, .morning]
        }
    }

    /// 왜 그 시간대인가 — 첫째로 권하는 시간대(`preferredBands.first`)를 두고 하는 말.
    var advice: String {
        switch self {
        case .focus: String(localized: "깊이 생각하는 일은 방해가 적고 머리가 맑은 아침에 잘 됩니다.")
        case .study: String(localized: "새로 배우는 일은 머리가 맑은 아침에 잘 들어옵니다.")
        case .creative: String(localized: "만드는 일은 끊기지 않는 긴 시간이 필요합니다. 아침이 가장 덜 끊깁니다.")
        case .admin: String(localized: "가볍게 처리하는 일은 오후에 몰아 두면 아침의 집중 시간을 아낍니다.")
        case .people: String(localized: "사람 만나는 일은 오후에 두면 아침의 집중 시간이 지켜집니다.")
        case .exercise: String(localized: "운동은 몸이 풀린 저녁에 힘이 잘 납니다.")
        case .errand: String(localized: "볼일과 집안일은 오후에 묶어 두면 한 번에 끝납니다.")
        }
    }

    // MARK: - 제목에서 짐작하기

    /// 제목에 든 말로 갈래를 짐작한다. 짚이는 말이 없으면 nil.
    ///
    /// 한글은 낱말 사이를 띄우지 않는 일이 많아 **포함**으로 보고, 로마자는 낱말의 **앞머리**로 본다 —
    /// 포함으로 보면 brunch 가 run 에, bread 가 read 에 걸린다.
    static func of(title: String) -> WorkKind? {
        let text = title.lowercased()
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let words = text.split { !($0.isLetter || $0.isNumber) }.map(String.init)

        var best: (kind: WorkKind, hits: Int)? = nil
        // 차례가 곧 동점일 때의 우선순위다 — 몸·사람·볼일처럼 뜻이 좁은 것이 앞에 선다.
        for kind in [WorkKind.exercise, .people, .errand, .study, .creative, .admin, .focus] {
            let hits = kind.hangulHints.filter { text.contains($0) }.count
                + kind.latinHints.filter { hint in words.contains { $0.hasPrefix(hint) } }.count
            if hits > 0, hits > (best?.hits ?? 0) { best = (kind, hits) }
        }
        return best?.kind
    }

    private var hangulHints: [String] {
        switch self {
        case .focus: ["개발", "코딩", "구현", "설계", "분석", "보고서", "문서 작성", "리팩", "디버", "버그",
                      "연구", "리서치", "제안서", "전략", "계획 세우", "검토"]
        case .study: ["공부", "강의", "수업", "시험", "복습", "예습", "암기", "독서", "책 읽", "논문", "인강",
                      "과제", "숙제", "자격증", "단어"]
        case .creative: ["글쓰기", "초안", "기획", "디자인", "그림", "작곡", "편집", "영상", "원고", "블로그",
                         "스케치", "아이디어", "촬영", "작사"]
        case .admin: ["메일", "답장", "정산", "결제", "예약", "신청", "서류", "제출", "청구", "영수증", "송금",
                      "이체", "연락", "가계부", "세금"]
        case .people: ["회의", "미팅", "통화", "전화", "면담", "상담", "약속", "모임", "만나", "인터뷰",
                       "데이트", "면접", "회식"]
        case .exercise: ["운동", "헬스", "러닝", "달리기", "조깅", "산책", "요가", "필라테스", "수영", "등산",
                         "자전거", "스트레칭", "축구", "테니스", "클라이밍", "근력"]
        case .errand: ["장보기", "마트", "청소", "빨래", "설거지", "병원", "은행", "우체국", "택배", "수리",
                       "미용실", "쓰레기", "요리", "세차", "약국"]
        }
    }

    private var latinHints: [String] {
        switch self {
        case .focus: ["code", "coding", "develop", "implement", "debug", "analy", "report", "research",
                      "spec", "refactor", "strategy", "architect"]
        case .study: ["study", "lecture", "exam", "reading", "course", "homework", "revision", "learn",
                      "class"]
        case .creative: ["write", "writing", "draft", "design", "draw", "edit", "brainstorm", "blog",
                         "sketch", "compose", "record"]
        case .admin: ["email", "mail", "reply", "invoice", "payment", "booking", "reserve", "submit",
                      "form", "expense", "tax", "paperwork"]
        case .people: ["meeting", "meet", "call", "interview", "sync", "lunch", "dinner", "coffee",
                       "standup", "appointment"]
        case .exercise: ["workout", "gym", "run", "running", "jog", "walk", "yoga", "swim", "hike",
                         "stretch", "exercise", "pilates", "cycling"]
        case .errand: ["shopping", "grocer", "clean", "laundry", "bank", "pharmacy", "errand", "cook",
                       "dishes", "repair", "haircut"]
        }
    }
}
