//
//  SeatPalette.swift
//  ScheduleDensityApp
//
//  새 디자인의 색과 작은 조각들. 색은 Assets 의 Seat* colorset (라이트 · 다크 · 고대비 네 모양).
//  무지개색은 빈자리의 것이고, 찬 자리는 회색, 앱 자신의 글자와 단추는 먹색이다.
//  예외는 하나: 노랑은 "5분이 나면 집는 조각".
//

import SwiftUI

enum Seat {
    static let ink = Color("SeatInk")
    static let sub = Color("SeatSub")
    static let bg = Color("SeatBg")
    static let card = Color("SeatCard")
    static let line = Color("SeatLine")
    static let taken = Color("SeatTaken")
    static let takenSoft = Color("SeatTakenSoft")
    static let piece = Color("SeatPiece")
    static let pieceInk = Color("SeatPieceInk")

    /// 세로줄의 빈자리 색 (0 = 빨강 … 6 = 보라).
    static func open(_ column: Int) -> Color {
        Color("Seat\(min(max(column, 0), SeatLoad.seatCount - 1) + 1)")
    }

    /// 벽돌 모서리.
    static let corner: CGFloat = 5

    /// 빈 시간처럼 짧게 적는 시간. 2 → "2시간", 1.5 → "1시간 30분".
    static func hours(_ value: Double) -> String { formatDuration(value) }

    /// 요일 이름 (기기 언어).
    static func weekday(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.wide))
    }

    static func shortWeekday(_ date: Date) -> String {
        date.formatted(.dateTime.weekday(.abbreviated))
    }

    static func monthDay(_ date: Date) -> String {
        date.formatted(.dateTime.month(.defaultDigits).day())
    }
}

/// 걸려 있는 날의 빗금. 색만이 아니라 무늬로 '하는 날'과 갈린다.
struct SeatHatch: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Seat.takenSoft))
            var path = Path()
            var x = -size.height
            while x < size.width + size.height {
                path.move(to: CGPoint(x: x, y: size.height))
                path.addLine(to: CGPoint(x: x + size.height, y: 0))
                x += 7
            }
            context.stroke(path, with: .color(Seat.taken), lineWidth: 3)
        }
        .accessibilityHidden(true)
    }
}

/// 화면 아래 주 단추. 먹색 바탕에 바탕색 글자.
struct SeatPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Seat.bg)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, 12)
            .background(Seat.ink.opacity(configuration.isPressed ? 0.8 : 1),
                        in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
    }
}

/// 작은 머리글 (고정폭 느낌의 보조 글자).
struct SeatCaption: View {
    let text: String
    init(_ text: String) { self.text = text }
    var body: some View {
        Text(text)
            .font(.footnote.monospacedDigit())
            .foregroundStyle(Seat.sub)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityAddTraits(.isHeader)
    }
}
