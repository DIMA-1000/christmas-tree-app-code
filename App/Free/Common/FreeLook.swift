import SwiftUI

/// Общий вид бесплатных приложений Тихой камеры: голубой шкаф, светлые матовые плашки, винный текст
enum FreeInk {
    static let title = Color(red: 0.40, green: 0.05, blue: 0.13)
    static let text = Color(red: 0.23, green: 0.08, blue: 0.11)
    static let wine = Color(red: 0.50, green: 0.09, blue: 0.16)
    static let rose = Color(red: 0.91, green: 0.28, blue: 0.36)
    static func font(_ s: CGFloat, _ w: Font.Weight = .bold) -> Font { .system(size: s, weight: w, design: .rounded) }
}

extension View {
    /// светлое матовое стекло под текстом
    func freePlate(corner: CGFloat = 22) -> some View {
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        return background {
            shape.fill(.ultraThinMaterial)
                .overlay(shape.fill(.white.opacity(0.5)))
                .overlay(shape.strokeBorder(.white.opacity(0.85), lineWidth: 1))
                .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
        }
    }

    /// маленькая прозрачная «‹» слева вверху и свайп от левого края. Названия нет: человек только что выбрал его в меню
    func freePage(back: @escaping () -> Void) -> some View {
        self
            .overlay(alignment: .topLeading) { FreeBack(action: back).padding(.leading, 6) }
            .edgeBack(back)
    }
}

/// «‹» бесплатных приложений: то же тёмное стекло, что у «‹» на остальных страницах, видна и на сакуре, и на голубом, палец попадает в зону 44 точки
private struct FreeBack: View {
    let action: () -> Void
    var body: some View {
        Button { Haptics.tap(); action() } label: {
            Image(systemName: "chevron.left").font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 32, height: 32).glassDisc(dark: true, flat: false)
                .frame(width: 44, height: 44).contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(L("back")).accessibilityIdentifier("back")
    }
}
