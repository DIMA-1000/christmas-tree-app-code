import SwiftUI

/// ✕ «убрать всё»: коротко — подсказка, удержали — по кругу бежит кольцо и ёлка очищается.
/// Палец закрывает кнопку, поэтому на время удержания правее видна её копия с тем же кольцом
struct HoldKey: View {
    let label: String
    /// без размытия — на главном экране
    var flat = false
    /// диаметр кружка; значок растёт вместе с ним
    var disc: CGFloat = 36
    let short: () -> Void
    let done: () -> Void
    @State private var run = false
    @State private var fired = false
    static let time = 1.0
    /// копия стоит примерно на сантиметр правее центра кнопки
    private static let twinShift: CGFloat = 62

    var body: some View {
        Image(systemName: "xmark").font(.system(size: 16 * disc / 36, weight: .semibold)).foregroundStyle(.white)
            .frame(width: disc, height: disc)
            .glassDisc(dark: true, flat: flat)
            .overlay { ring }
            .scaleEffect(run ? 1.12 : 1)
            .frame(width: max(44, disc + 6), height: max(44, disc + 6)).contentShape(Circle())
            .onLongPressGesture(minimumDuration: Self.time, maximumDistance: 40) {
                fired = true
                // ёлка опустела, кнопка побледнела: кольцо убираем сами
                withAnimation(.easeOut(duration: 0.2)) { run = false }
                done()
            } onPressingChanged: { down in press(down) }
            .overlay { twin }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(L(label)).accessibilityAddTraits(.isButton)
            .accessibilityAction { done() }
            .accessibilityIdentifier(label)
    }

    private var ring: some View {
        Circle().trim(from: 0, to: run ? 1 : 0)
            .stroke(Theme.pink, style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
            .rotationEffect(.degrees(-90)).padding(-3.5)
    }

    /// копия рядом с пальцем: крупнее, на тёмной подложке, касаний не ловит
    private var twin: some View {
        let d = disc * 1.25
        return Image(systemName: "xmark").font(.system(size: 16 * d / 36, weight: .bold)).foregroundStyle(.white)
            .frame(width: d, height: d)
            .background(Circle().fill(.black.opacity(0.8)))
            .overlay(Circle().strokeBorder(.white.opacity(0.3), lineWidth: 0.8))
            .overlay { ring }
            .shadow(color: .black.opacity(0.5), radius: 5)
            .fixedSize()
            // своя скорость только у появления: кольцо бежит как на кнопке
            .animation(.easeOut(duration: 0.16)) { $0.opacity(run ? 1 : 0).scaleEffect(run ? 1 : 0.6) }
            .offset(x: Self.twinShift)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func press(_ down: Bool) {
        if down {
            fired = false
            Haptics.tap()
            withAnimation(.linear(duration: Self.time)) { run = true }
        } else {
            withAnimation(.easeOut(duration: 0.2)) { run = false }
            if !fired { short() }
        }
    }
}
