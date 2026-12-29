import SwiftUI

/// «‹», «✕» и мелкие полупрозрачные кнопки — одинаковые на всех экранах
struct GlassKey: View {
    let symbol: String
    let label: String
    var dark = false
    var tint: Color?
    /// без размытия — на главном экране
    var flat = false
    /// диаметр кружка; значок растёт вместе с ним
    var disc: CGFloat = 36
    let action: () -> Void
    var body: some View {
        Button { Haptics.tap(); action() } label: {
            Image(systemName: symbol)
                .font(.system(size: 16 * disc / 36, weight: .semibold))
                .foregroundStyle(tint ?? (dark ? .white : .black.opacity(0.75)))
                .frame(width: disc, height: disc)
                .glassDisc(dark: dark, flat: flat)
                .frame(width: max(44, disc + 6), height: max(44, disc + 6))
                .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(L(label))
        .accessibilityIdentifier(label)
    }
}
