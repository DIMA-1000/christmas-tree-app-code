import SwiftUI

/// Покупка в меню «Всё приложение навсегда»: спокойная жёлтая плашка, цена из App Store обведена тонким контуром
struct GoldRow: View, Equatable {
    let title: String
    let price: String?
    let tall: CGFloat
    let action: () -> Void

    private static let ink = Color(hex: 0x35260A)

    static func == (a: GoldRow, b: GoldRow) -> Bool { a.title == b.title && a.price == b.price && a.tall == b.tall }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        Button { Haptics.tap(); action() } label: {
            // компактная: текст и цена плюс небольшой отступ, не во всю ширину
            HStack(spacing: 10) {
                // длинный язык на SE: чуть мельче, но не меньше 14
                Text(title).font(.system(size: 16, weight: .bold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.875)
                if let price {
                    Text(price).font(.system(size: 15, weight: .bold, design: .rounded)).lineLimit(1).fixedSize()
                        .padding(.horizontal, 12).frame(height: 28)
                        .overlay(Capsule().strokeBorder(Self.ink.opacity(0.6), lineWidth: 1))
                }
            }
            .foregroundStyle(Self.ink)
            .padding(.leading, 18).padding(.trailing, 10).frame(minHeight: tall)
            .background(shape.fill(LinearGradient(colors: [Color(hex: 0xD9C288), Color(hex: 0xC9AE6C)], startPoint: .top, endPoint: .bottom)))
            .overlay(shape.strokeBorder(.white.opacity(0.33), lineWidth: 0.8).allowsHitTesting(false))
            .contentShape(shape)
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("menu.buy")
    }
}
