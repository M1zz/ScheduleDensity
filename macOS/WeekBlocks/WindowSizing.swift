import AppKit
import SwiftUI

/// **보는 것마다 창의 폭이 다르다.**
/// 오늘 시간표 하나만 볼 때 넓은 창은 오른쪽이 텅 비어 보이고, 한 주를 볼 때 좁은 창은 칸이 찌그러진다.
/// 그래서 모드마다 폭을 따로 둔다 — 처음엔 기본 폭으로, 사람이 그 모드에서 창을 늘이거나 줄이면 그 폭을 기억한다
/// (시스템 설정이 화면마다 창 높이를 바꾸는 것과 같은 생각). 높이는 건드리지 않는다.
///
/// 전체 화면이거나 확대(줌)해 둔 창은 그대로 둔다 — 그때는 내용만 다시 놓인다.
enum WindowMode: String {
    /// 오늘 시간표 한 장.
    case today
    /// 오늘 시간표 + 옆의 할 일 판.
    case todaySides
    /// 계획 보기 (한 주 · 다른 날).
    case plan

    /// 처음 여는 폭. 오늘은 시간표 최대폭 720 + 바깥 여백, 할 일과 함께면 1100 + 여백.
    var defaultWidth: CGFloat {
        switch self {
        case .today: 780
        case .todaySides: 1150
        case .plan: 1280
        }
    }

    fileprivate var storageKey: String { "windowWidth.v2.\(rawValue)" }
}

/// 창을 붙잡아 모드에 맞는 폭으로 옮기고, 사람이 손으로 맞춘 폭을 기억한다.
@MainActor
final class WindowSizer {
    private weak var window: NSWindow?
    private var mode: WindowMode = .today
    private var resizeObserver: NSObjectProtocol?
    /// 우리가 창을 옮기는 동안 생기는 크기 변화는 사람의 뜻이 아니다.
    private var isApplying = false

    func attach(_ window: NSWindow, mode: WindowMode, rightToLeft: Bool) {
        guard self.window !== window else { return }
        self.window = window
        self.mode = mode
        if let resizeObserver { NotificationCenter.default.removeObserver(resizeObserver) }
        // 손으로 창 가장자리를 끌어 놓은 순간에만 적는다 (끄는 중간 값은 적지 않는다).
        resizeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didEndLiveResizeNotification, object: window, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.rememberCurrentWidth() }
        }
        // 이 모드에서 맞춰 둔 폭이 없으면(처음 켠 날) 기본 폭으로 연다.
        // 있으면 시스템이 되살린 창 그대로 — 지난번 그 사람이 쓰던 창이다.
        if UserDefaults.standard.object(forKey: mode.storageKey) == nil {
            apply(mode, rightToLeft: rightToLeft, animated: false)
        }
    }

    /// 모드가 바뀌었다 — 그 모드의 폭으로 창을 옮긴다.
    func switchTo(_ newMode: WindowMode, rightToLeft: Bool, animated: Bool) {
        guard newMode != mode else { return }
        mode = newMode
        guard let window else { return }
        let target = width(for: newMode)
        // 넓힐 때는 바로 — SwiftUI 가 새 최소 폭으로 창을 먼저 덜컥 밀기 전에 부드럽게 늘인다.
        // 좁힐 때는 한 차례 뒤에 — 그래야 새 최소 폭(더 작은 값)이 먼저 자리 잡아 줄어들 수 있다.
        if target >= window.frame.width {
            apply(newMode, rightToLeft: rightToLeft, animated: animated)
        } else {
            shrinkWhenAllowed(to: newMode, target: target, rightToLeft: rightToLeft,
                              animated: animated, triesLeft: 30)
        }
    }

    /// 줄일 때는 **SwiftUI 가 최소 폭을 내려 줄 때까지** 기다린다.
    /// 주간의 펼침이 접히는 동안(→ DayWeekExpansion) 창의 최소 폭은 한동안 주간 값(980)에 머문다 —
    /// 그 사이에 줄이면 SwiftUI 가 곧바로 도로 넓혀 창이 그대로였다. 0.05초마다 보고, 1.5초면 그만둔다.
    private func shrinkWhenAllowed(to newMode: WindowMode, target: CGFloat, rightToLeft: Bool,
                                   animated: Bool, triesLeft: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { [weak self] in
            guard let self, self.mode == newMode, let window = self.window else { return }
            if self.minimumWidth(of: window) <= target + 1 || triesLeft <= 0 {
                self.apply(newMode, rightToLeft: rightToLeft, animated: animated)
            } else {
                self.shrinkWhenAllowed(to: newMode, target: target, rightToLeft: rightToLeft,
                                       animated: animated, triesLeft: triesLeft - 1)
            }
        }
    }

    /// 창이 지금 허락하는 가장 좁은 바깥 폭. SwiftUI 는 contentMinSize 로 건다.
    private func minimumWidth(of window: NSWindow) -> CGFloat {
        let content = window.frameRect(forContentRect: NSRect(origin: .zero, size: window.contentMinSize)).width
        return max(content, window.minSize.width)
    }

    private func width(for mode: WindowMode) -> CGFloat {
        let stored = UserDefaults.standard.double(forKey: mode.storageKey)
        return stored > 0 ? stored : mode.defaultWidth
    }

    private func rememberCurrentWidth() {
        guard !isApplying, let window, !isFixedByUser(window) else { return }
        // 사람이 가장자리를 끌어 놓은 때만 — 앱이 창을 움직이는 애니메이션도 '크기 조절 끝' 알림을 보낸다.
        // 그 알림이 늦게 오면 이미 바뀐 모드에 앞 모드의 폭이 적혔다 (일간인데 1280).
        switch NSApp.currentEvent?.type {
        case .leftMouseUp?, .leftMouseDragged?: break
        default: return
        }
        UserDefaults.standard.set(Double(window.frame.width), forKey: mode.storageKey)
    }

    /// 전체 화면 · 확대한 창은 사람이 크기를 정해 둔 것이다.
    private func isFixedByUser(_ window: NSWindow) -> Bool {
        window.styleMask.contains(.fullScreen) || window.isZoomed
    }

    private func apply(_ mode: WindowMode, rightToLeft: Bool, animated: Bool) {
        guard let window, !isFixedByUser(window) else { return }
        var frame = window.frame
        var width = max(width(for: mode), minimumWidth(of: window))
        if let visible = (window.screen ?? NSScreen.main)?.visibleFrame {
            width = min(width, visible.width)
            // 할 일 판이 붙는 쪽으로 자란다 — 반대쪽 끝은 제자리 (오른쪽에서 왼쪽으로 쓰는 말이면 거꾸로).
            if rightToLeft { frame.origin.x = frame.maxX - width }
            frame.size.width = width
            // 화면 밖으로 나가면 나간 만큼만 안으로 민다.
            if frame.maxX > visible.maxX { frame.origin.x = visible.maxX - width }
            if frame.minX < visible.minX { frame.origin.x = visible.minX }
        } else {
            if rightToLeft { frame.origin.x = frame.maxX - width }
            frame.size.width = width
        }
        guard abs(frame.width - window.frame.width) > 1 || abs(frame.minX - window.frame.minX) > 1 else { return }
        stepper?.invalidate()
        if animated {
            step(window, from: window.frame, to: frame)
        } else {
            isApplying = true
            window.setFrame(frame, display: true)
            isApplying = false
        }
    }

    /// **창을 한 프레임씩 직접 옮긴다.**
    /// AppKit 의 창 애니메이션(`animator().setFrame`)을 쓰면 창이 '크기 조절 중'(inLiveResize)이 되고,
    /// SwiftUI 는 그동안 애니메이션을 끈다 — 오늘 하루가 양옆으로 늘어나 한 주가 되는 펼침이
    /// (→ DayWeekExpansion) 툭 끊겨 바로 바뀌었다. 한 번에 조금씩 setFrame 하면 크기 조절 중이 아니라
    /// 펼침이 그대로 흐르고, 펼침도 매 프레임 지금 폭으로 다시 재므로 둘이 함께 움직인다.
    private var stepper: Timer?
    private static let stepDuration: TimeInterval = 0.45

    private func step(_ window: NSWindow, from start: NSRect, to end: NSRect) {
        let began = CACurrentMediaTime()
        isApplying = true
        let timer = Timer(timeInterval: 1.0 / 120, repeats: true) { [weak self, weak window] timer in
            MainActor.assumeIsolated {
                guard let self, let window else { timer.invalidate(); return }
                let t = min(1, (CACurrentMediaTime() - began) / Self.stepDuration)
                // 천천히 떠나 천천히 닿는다 — 펼침의 스프링(→ DayWeekExpansion.animation)과 결을 맞춘다.
                let e = CGFloat(t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2)
                let frame = NSRect(x: (start.minX + (end.minX - start.minX) * e).rounded(),
                                   y: start.minY,
                                   width: (start.width + (end.width - start.width) * e).rounded(),
                                   height: start.height)
                window.setFrame(frame, display: true, animate: false)
                if t >= 1 {
                    timer.invalidate()
                    self.isApplying = false
                }
            }
        }
        // 메뉴를 열거나 끄는 중에도(이벤트 추적 모드) 멈추지 않게.
        RunLoop.main.add(timer, forMode: .common)
        stepper = timer
    }
}

/// 이 뷰가 놓인 창을 찾아 건네준다.
struct WindowReader: NSViewRepresentable {
    let onWindow: (NSWindow) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async { [weak view] in
            if let window = view?.window { onWindow(window) }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        if let window = nsView.window { onWindow(window) }
    }
}

extension View {
    /// 보는 모드에 따라 창 폭을 맞춘다 (→ WindowSizer).
    func sizesWindow(for mode: WindowMode) -> some View {
        modifier(WindowSizingModifier(mode: mode))
    }
}

private struct WindowSizingModifier: ViewModifier {
    let mode: WindowMode
    @State private var sizer = WindowSizer()
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .background(WindowReader { window in
                // UI 시험은 창 크기를 시험이 정한다 — 창 폭을 시험할 때만 `-sizesWindow` 로 켠다.
                guard !LaunchEnvironment.isUITesting || ProcessInfo.processInfo.arguments.contains("-sizesWindow") else { return }
                sizer.attach(window, mode: mode, rightToLeft: layoutDirection == .rightToLeft)
            })
            .onChange(of: mode) { _, new in
                sizer.switchTo(new, rightToLeft: layoutDirection == .rightToLeft, animated: !reduceMotion)
            }
    }
}
