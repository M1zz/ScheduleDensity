//
//  SeatAdviceBar.swift
//  ScheduleDensityApp
//
//  입력 화면 아래에 서는 한 묶음: 넘치는 날 한 줄과, 있으면 제안 한두 줄.
//  색만으로 말하지 않는다 (세모 그림 + 글). 막지 않는다. 무시하고 그대로 저장할 수 있다.
//  알릴 것이 없으면 아무것도 그리지 않는다.
//

import SwiftUI

struct SeatAdviceBar: View {
    let warning: SeatAdvisor.Warning?
    let suggestions: [SeatAdvisor.Suggestion]
    let apply: (SeatAdvisor.Suggestion) -> Void

    static func dateText(_ date: Date) -> String {
        date.formatted(.dateTime.month().day().weekday(.abbreviated))
    }

    var body: some View {
        if let warning {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(Self.dateText(warning.date))
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(Seat.sub)
                        Text(SeatWording.overload(warning.reason))
                            .font(.subheadline.weight(.semibold))
                    }
                }
                .foregroundStyle(Seat.ink)
                .accessibilityElement(children: .combine)

                ForEach(Array(suggestions.enumerated()), id: \.offset) { _, suggestion in
                    HStack(spacing: 10) {
                        Text(Self.text(for: suggestion))
                            .font(.footnote)
                            .foregroundStyle(Seat.sub)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Button(Self.buttonTitle(for: suggestion)) { apply(suggestion) }
                            .font(.footnote.weight(.bold))
                            .foregroundStyle(Seat.ink)
                            .padding(.horizontal, 10)
                            .frame(minHeight: 36)
                            .overlay { RoundedRectangle(cornerRadius: Seat.corner).strokeBorder(Seat.ink, lineWidth: 1.5) }
                            .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Seat.card)
            .overlay(alignment: .top) { Seat.line.frame(height: 1) }
            .transition(.opacity)
        }
    }

    static func text(for suggestion: SeatAdvisor.Suggestion) -> String {
        switch suggestion {
        case .moveStart(let date, _):
            return String(localized: "\(dateText(date))부터 시작하면 넘치는 날이 없어요")
        case .splitInTwo:
            return String(localized: "이틀로 나누면 두 날 모두 빈 시간이 남아요")
        }
    }

    static func buttonTitle(for suggestion: SeatAdvisor.Suggestion) -> String {
        switch suggestion {
        case .moveStart: return String(localized: "그날로 옮기기")
        case .splitInTwo: return String(localized: "이틀로 나누기")
        }
    }
}
