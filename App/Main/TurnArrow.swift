import SwiftUI

/// Тонкая стрелка ↔ под ёлкой, у самой линии: здесь пальцем вбок листают ёлки. Посередине просвет под подставку. Касаний не ловит
struct TurnArrow: View {
    let layout: DecorLayout

    var body: some View {
        let belt = layout.swipeBelt, gap = layout.turnArrowGap, mid = layout.scene.midX, y = layout.turnArrowY
        // одинаковые половинки, обе внутри полосы (на SE правая кнопка ёлки стоит левее столбика плиток — полоса не по середине)
        let half = max(0, min(mid - gap / 2 - belt.minX, belt.maxX - mid - gap / 2) - 6)
        ZStack(alignment: .topLeading) {
            side(left: true).frame(width: half).position(x: mid - gap / 2 - half / 2, y: y)
            side(left: false).frame(width: half).position(x: mid + gap / 2 + half / 2, y: y)
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// «‹——» слева от подставки и «——›» справа
    private func side(left: Bool) -> some View {
        HStack(spacing: -4) {
            if left { Image(systemName: "chevron.left") }
            Capsule().frame(height: 1)
            if !left { Image(systemName: "chevron.right") }
        }
        .font(.system(size: 10, weight: .medium))
        .foregroundStyle(.white.opacity(0.62))
        .shadow(color: .black.opacity(0.55), radius: 1.5)
    }
}
