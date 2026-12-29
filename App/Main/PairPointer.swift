import SwiftUI

/// 24.12 (владелец): «человек застревает, несколько кликов не может повесить — стрелочкой покажи туда, небольшой, на эти два сердечка».
/// После 2 промахов подряд с парой в руке — маленькая полупрозрачная стрелка слева от пунктирного квадрата пары вверху справа,
/// смотрит на ту половинку, что повиснет следующей. Без текста; мягко покачивается; гаснет через 3 секунды или при успешной постановке (EditorModel.point)
struct PairPointer: View {
    @State private var sway = false

    var body: some View {
        Image(systemName: "arrow.right")
            .font(.system(size: 19, weight: .bold))
            .foregroundStyle(.white.opacity(0.82))
            .shadow(color: .black.opacity(0.35), radius: 3, y: 1)
            .offset(x: sway ? 3 : -3)
            .onAppear { withAnimation(.easeInOut(duration: 0.55).repeatForever(autoreverses: true)) { sway = true } }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// середина половинки n в квадрате пары (HandView: картинки side·pairPart с полями 4 одна над другой через 4)
    static func center(of n: Int, hand: CGRect, side: CGFloat) -> CGPoint {
        let row = side * DecorLayout.pairPart + 12
        return CGPoint(x: hand.minX - 16, y: hand.midY + (n == 0 ? -row : row) / 2)
    }
}
