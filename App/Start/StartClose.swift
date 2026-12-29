import SwiftUI

/// р8 (владелец 24.12): крупный красный стеклянный ✕ в углу блока «Украшаем с друзьями», пока есть незаконченная ёлка.
/// Появился первый экран — рядом на 3 секунды загорается «Закрыть ёлку» и тает. Короткое нажатие — подсказка
/// «Нажмите и удерживайте, чтобы закрыть ёлку»; удержание 2 секунды — по кругу бежит белое кольцо, ёлка закрывается
/// (создатель — у всех, участник — только выходит сам), крестик исчезает, блок снова создаёт новую чистую ёлку
struct StartCloseKey: View {
    /// крупность первого экрана (StartMetrics.k)
    let k: CGFloat
    /// стеклянный край блока: кружок сидит в его углу
    let rim: CGFloat
    /// самая большая ширина подписи
    let room: CGFloat
    let close: () -> Void
    @State private var run = false
    @State private var fired = false
    @State private var note: CloseHold.Note = .none
    @State private var noteTask: Task<Void, Never>?

    var body: some View {
        let d = CloseHold.disc(k), t = CloseHold.touch(k), edge = CloseHold.inset(rim: rim, k: k, corner: WideGlass.radius) - (t - d) / 2
        HStack(spacing: 4 * k) {
            if note != .none || run { label.transition(.opacity) }
            disc(d)
                .frame(width: t, height: t).contentShape(Circle())
                .onLongPressGesture(minimumDuration: CloseHold.hold, maximumDistance: 40) { done() } onPressingChanged: { press($0) }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(L("start.close")).accessibilityAddTraits(.isButton)
                .accessibilityAction { done() }
                .accessibilityIdentifier("start.close")
        }
        .padding(.top, edge).padding(.trailing, edge)
        .task { show(.label, for: CloseHold.label) }
        .onDisappear { noteTask?.cancel(); noteTask = nil }
    }

    /// красный стеклянный пузырь: глубокий красный, блик сверху, светлая грань, мягкое красное свечение
    private func disc(_ d: CGFloat) -> some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [Color(hex: 0xFF6A72), Color(hex: 0xE02438), Color(hex: 0x930B1C)],
                                         center: UnitPoint(x: 0.42, y: 0.34), startRadius: 0, endRadius: d * 0.62))
            Ellipse().fill(LinearGradient(colors: [.white.opacity(0.55), .white.opacity(0)], startPoint: .top, endPoint: .bottom))
                .frame(width: d * 0.66, height: d * 0.38).offset(y: -d * 0.22)
            Image(systemName: "xmark").font(.system(size: d * 0.4, weight: .bold)).foregroundStyle(.white)
                .shadow(color: Color(hex: 0x5C0010).opacity(0.55), radius: 1, y: 1)
            Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.9), .white.opacity(0.22)], startPoint: .top, endPoint: .bottom), lineWidth: 1.3)
        }
        .frame(width: d, height: d)
        .overlay {
            // кольцо удержания: дорожка и бегущий белый круг
            // кольцо целиком внутри скруглённого угла блока (CloseHold.inside)
            let pad = -(CloseHold.ringGap + CloseHold.ringLine / 2)
            Circle().stroke(Color.white.opacity(run ? 0.25 : 0), lineWidth: CloseHold.ringLine).padding(pad)
            Circle().trim(from: 0, to: run ? 1 : 0)
                .stroke(Color.white, style: StrokeStyle(lineWidth: CloseHold.ringLine, lineCap: .round))
                .rotationEffect(.degrees(-90)).padding(pad)
                .shadow(color: Color(hex: 0xFF3B4E).opacity(0.8), radius: 3)
        }
        .shadow(color: Color(hex: 0xE02438).opacity(0.45), radius: 8, y: 2)
        .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
        .scaleEffect(run ? 1.05 : 1)
    }

    /// подпись рядом: тёмное стекло, белые буквы (не мельче 14 pt)
    private var label: some View {
        Text(L(note == .hint ? "start.close.hint" : "start.close"))
            .font(.system(size: 15 * k, weight: .semibold, design: .rounded))
            .foregroundStyle(.white).lineLimit(2).minimumScaleFactor(0.9)
            .multilineTextAlignment(.trailing)
            .padding(.horizontal, 11 * k).padding(.vertical, 6 * k)
            .background(RoundedRectangle(cornerRadius: 13 * k, style: .continuous).fill(Color.black.opacity(0.62)))
            .overlay(RoundedRectangle(cornerRadius: 13 * k, style: .continuous).strokeBorder(Color.white.opacity(0.22), lineWidth: 0.8))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: room, alignment: .trailing)
            .allowsHitTesting(false).accessibilityHidden(true)
    }

    /// подпись загорается и тает своей анимацией: общая неявная анимация перебила бы 2-секундный бег кольца
    private func show(_ n: CloseHold.Note, for seconds: Double) {
        noteTask?.cancel()
        withAnimation(.easeOut(duration: 0.35)) { note = n }
        noteTask = Task {
            try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
            if !Task.isCancelled { withAnimation(.easeOut(duration: 0.35)) { note = .none } }
        }
    }

    private func press(_ down: Bool) {
        if down {
            fired = false
            Haptics.click()
            noteTask?.cancel()
            withAnimation(.easeOut(duration: 0.2)) { note = .label }
            withAnimation(.linear(duration: CloseHold.hold)) { run = true }
        } else {
            withAnimation(.easeOut(duration: 0.2)) { run = false }
            // ёлка уже закрыта (done) — крестик уходит, подсказка не нужна
            guard CloseHold.released(fired: fired) == .hint else { return }
            show(.hint, for: CloseHold.hint)
        }
    }

    private func done() {
        guard !fired else { return }
        fired = true
        noteTask?.cancel()
        note = .none
        run = false
        Haptics.tap()
        close()
    }
}
