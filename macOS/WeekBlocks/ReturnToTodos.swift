//
//  ReturnToTodos.swift
//  WeekBlocks
//
//  **시간표에 놓은 것을 할 일로 되돌리는 길.** 놓은 직후에는 아래에 잠깐 서는 단추로,
//  그 뒤에는 블록을 오른쪽 클릭해서. 아이폰과 같은 말, 같은 규칙이다 (→ PlanBlock.canReturn).
//

import SwiftUI

/// 블록 메뉴가 쓰는 길. 한 주 칸 · 시간축 · 일간이 모두 ContentView 의 같은 함수를 부른다.
struct ReturnToTodos {
    let isPossible: (PlanBlock) -> Bool
    let perform: (PlanBlock) -> Void
}

extension EnvironmentValues {
    @Entry var returnToTodos: ReturnToTodos? = nil
}

/// 블록 메뉴의 '할 일로 되돌리기'. 되돌리면 잃는 것이 있는 블록에는 서지 않는다.
struct ReturnToTodosButton: View {
    @Environment(\.returnToTodos) private var returnToTodos
    let block: PlanBlock

    var body: some View {
        if let returnToTodos, returnToTodos.isPossible(block) {
            Button { returnToTodos.perform(block) } label: {
                Label("할 일로 되돌리기", systemImage: "arrow.uturn.backward")
            }
        }
    }
}

/// 놓은 직후 8초 동안 서는 '되돌리기'.
struct UndoPlacementButton: View {
    let action: () -> Void
    let onExpire: () -> Void

    var body: some View {
        Button(action: action) {
            Label("되돌리기", systemImage: "arrow.uturn.backward")
                .font(.body.weight(.semibold))
                .foregroundStyle(Color.primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.regularMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.primary.opacity(0.1), lineWidth: 1))
                .shadow(color: .black.opacity(0.12), radius: 10, y: 3)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help("할 일로 되돌리기")
        .accessibilityIdentifier("undo-placement")
        .padding(.bottom, 16)
        .task {
            try? await Task.sleep(for: .seconds(8))
            guard !Task.isCancelled else { return }
            onExpire()
        }
    }
}
