//
//  SeatQuestionRows.swift
//  ScheduleDensityApp
//
//  새 디자인의 물음 둘. 물음과 예 · 아니오만 남긴다 (까닭은 물음을 누르면 나온다).
//  결과는 벽돌 모양으로 보인다: 짧은 노란 벽돌 = 조각, 긴 테두리 벽돌 = 덩어리.
//  판정과 저장 규칙은 지금 화면(FragmentQuestionRows)과 같다.
//

import SwiftUI

struct SeatQuestionRows: View {
    let title: String
    let hours: Double
    @Binding var pick: FragmentPick
    @State private var opened: FragmentQuestion?

    private var advice: StepAdvice {
        TodoSplitAdvisor.advice(title: title, durationHours: hours, pick: pick)
    }

    var body: some View {
        ForEach(FragmentQuestion.allCases) { question in
            row(question)
        }
        SeatVerdict(advice: advice)
        if pick.isSet {
            Button("앱 판정으로 되돌리기") { pick = .none }
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Seat.ink)
        }
    }

    private func row(_ question: FragmentQuestion) -> some View {
        let answer = advice.answer(to: question)
        return VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) { opened = opened == question ? nil : question }
            } label: {
                HStack(alignment: .firstTextBaseline) {
                    Text(question.text)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Seat.ink)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Image(systemName: opened == question ? "chevron.up" : "chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Seat.sub)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(Text(answer.reason))

            if opened == question {
                Text(answer.reason)
                    .font(.footnote)
                    .foregroundStyle(Seat.sub)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack(spacing: 8) {
                choice(String(localized: "예"), value: true, question: question, selected: answer.isYes)
                choice(String(localized: "아니오"), value: false, question: question, selected: !answer.isYes)
            }
        }
        .padding(.vertical, 6)
    }

    private func choice(_ label: String, value: Bool, question: FragmentQuestion, selected: Bool) -> some View {
        Button {
            // 고른 값이 앱 판정과 같으면 답을 저장하지 않는다 (→ FragmentQuestionRows.binding).
            let appAnswer = TodoSplitAdvisor.advice(title: title, durationHours: hours, pick: .none)
                .answer(to: question).isYes
            pick.set(value == appAnswer ? nil : value, for: question)
        } label: {
            HStack(spacing: 5) {
                if selected { Image(systemName: "checkmark").font(.footnote.weight(.bold)) }
                Text(label).fontWeight(.semibold)
            }
            .foregroundStyle(selected ? Seat.bg : Seat.sub)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(selected ? Seat.ink : Color.clear, in: RoundedRectangle(cornerRadius: Seat.corner))
            .overlay {
                RoundedRectangle(cornerRadius: Seat.corner).strokeBorder(Seat.line, lineWidth: selected ? 0 : 1.5)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(question.text) \(label)")
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// 두 답이 합쳐져 무엇이 되는가. 벽돌 모양과 한 줄.
struct SeatVerdict: View {
    let advice: StepAdvice

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Group {
                    if advice.isFragment {
                        RoundedRectangle(cornerRadius: Seat.corner).fill(Seat.piece).frame(width: 44, height: 24)
                    } else {
                        RoundedRectangle(cornerRadius: Seat.corner).strokeBorder(Seat.ink, lineWidth: 2).frame(width: 110, height: 24)
                    }
                }
                .accessibilityHidden(true)
                Text(advice.verdict)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Seat.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("앱이 먼저 답해 둡니다. 틀렸을 때만 고치세요.")
                .font(.footnote)
                .foregroundStyle(Seat.sub)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
}
