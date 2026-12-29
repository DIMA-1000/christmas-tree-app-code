import SwiftUI

/// «Auto» над лентой — кнопка Тихой камеры: тёмная капсула с золотым кантом, включена — розовое свечение
struct AutoKey: View {
    let on: Bool
    let width: CGFloat
    let height: CGFloat
    let action: () -> Void
    /// время вышло
    let finish: () -> Void
    /// как в Тихой камере: 290 секунд, остаток — цифрами в кнопке
    static let total = 290
    @State private var left = AutoKey.total

    var body: some View {
        Button { Haptics.tap(); action() } label: {
            ZStack {
                Capsule().fill(Color(white: 0.30))
                if on {
                    Capsule().fill(RadialGradient(colors: [Theme.pink.opacity(0.85), Theme.pink.opacity(0)], center: .center, startRadius: 1, endRadius: width * 0.55)).padding(2)
                }
                HStack(spacing: 2) {
                    // не мельче 12 и без сжатия: пока Auto идёт, в кнопке только остаток секунд (розовое свечение — «включено»)
                    if !on { Text("Auto").font(.system(size: max(12, height * 0.52), weight: .heavy, design: .rounded)).foregroundStyle(Theme.lilac) }
                    if on { Text("\(left)").font(.system(size: max(13, height * 0.56), weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(.white) }
                }
                .lineLimit(1).padding(.horizontal, 4)
            }
            .frame(width: width, height: height)
            .overlay(Capsule().strokeBorder(LinearGradient(colors: [Color(red: 0.98, green: 0.90, blue: 0.62), Color(red: 0.70, green: 0.55, blue: 0.22), Color(red: 0.95, green: 0.84, blue: 0.52)],
                                                           startPoint: .top, endPoint: .bottom), lineWidth: 1.4))
            .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
            // вниз зона не растёт: там птичка
            .padding(.top, 10).padding(.horizontal, 6).contentShape(Rectangle()).padding(.top, -10).padding(.horizontal, -6)
        }
        .buttonStyle(PressStyle())
        .task(id: on) {
            guard on else { return }
            let end = Date().addingTimeInterval(TimeInterval(Self.total))
            left = Self.total
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                if Task.isCancelled { return }
                left = max(0, Int(end.timeIntervalSinceNow.rounded()))
                if left == 0 { finish(); return }
            }
        }
        .accessibilityLabel("Auto").accessibilityAddTraits(on ? .isSelected : [])
    }
}
