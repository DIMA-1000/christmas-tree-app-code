import SwiftUI

/// Кнопки поверх ёлки: коснулись экрана — горят 5 секунд, потом чуть бледнеют и не отвлекают. Нажимаются всегда.
/// р8 (владелец 24.12): никогда не тают до невидимых — бледные всё равно хорошо видны (dim)
@MainActor
final class Wake: ObservableObject {
    @Published private(set) var bright = true
    static let time: UInt64 = 5
    /// яркость после 5 секунд покоя и пока палец на ёлке: полупрозрачно, но видно (было 0,42 — кнопки почти пропадали)
    static let dim = 0.78
    private var sleep: Task<Void, Never>?

    func touch() {
        if !bright { bright = true }
        sleep?.cancel()
        guard !Self.pinned else { return }
        sleep = Task { [weak self] in
            try? await Task.sleep(nanoseconds: Self.time * 1_000_000_000)
            if !Task.isCancelled { self?.bright = false }
        }
    }

    /// в автотесте кнопки не бледнеют: снимки одинаковые
    private static let pinned: Bool = {
        #if DEBUG
        let a = ProcessInfo.processInfo.arguments
        return !a.contains("-pale") && (a.contains("-demo") || a.contains("-fresh"))
        #else
        return false
        #endif
    }()
}

/// Яркость одной кнопки. Слушает Wake сама: ни блок кнопок, ни ёлка из-за неё не перестраиваются.
/// С VoiceOver и «Понижением прозрачности» кнопка не бледнеет. Бледная — не бледнее своей яркости full (неактивная остаётся какой была)
private struct WakeFade: ViewModifier {
    @ObservedObject var wake: Wake
    let full: Double
    /// палец на ёлке: кнопка бледная сразу
    let low: Bool
    @Environment(\.accessibilityVoiceOverEnabled) private var voice
    @Environment(\.accessibilityReduceTransparency) private var solid

    func body(content: Content) -> some View {
        let on = (wake.bright && !low) || voice || solid
        // анимация только у яркости: кольцо «убрать всё» и нажатие идут со своей скоростью
        content.animation(.easeOut(duration: on ? 0.12 : 0.35)) { $0.opacity(on ? full : min(full, Wake.dim)) }
    }
}

extension View {
    /// full — яркость сразу после касания; low — палец на ёлке, кнопка бледная (но видна)
    func fades(_ wake: Wake, full: Double = 1, low: Bool = false) -> some View { modifier(WakeFade(wake: wake, full: full, low: low)) }
}
