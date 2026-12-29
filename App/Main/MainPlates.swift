import SwiftUI

/// Цифры 3, 2, 1 и плашка «нажмите и удерживайте ✕»
struct MainPlates: View {
    @ObservedObject var model: EditorModel
    let layout: DecorLayout
    let lang: String

    var body: some View {
        // между кнопками слева и лентой
        let full = layout.size, left = layout.trash.x + layout.topDisc / 2 + 10, right = layout.rail.minX - 10
        ZStack(alignment: .topLeading) {
            if let n = model.count {
                // крупно посередине ёлки: кнопки внизу не закрывает. Тёмный круг стоит на месте все три секунды,
                // меняются только цифры — читается и на пёстрой ёлке
                let d: CGFloat = layout.small ? 112 : 136
                Circle().fill(Color.black.opacity(0.42))
                    .overlay(Circle().strokeBorder(.white.opacity(0.25), lineWidth: 1))
                    .frame(width: d, height: d)
                    .position(x: layout.scene.midX, y: layout.scene.midY)
                    .transition(.opacity)
                Text("\(n)").font(.system(size: layout.small ? 76 : 92, weight: .bold, design: .rounded)).foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.5), radius: 6, y: 2)
                    .frame(width: d, height: d)
                    .id(n).transition(.scale(scale: 1.35).combined(with: .opacity))
                    .position(x: layout.scene.midX, y: layout.scene.midY)
            }
            if model.warn, !model.lit {
                Text(L("clear.hold")).font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).multilineTextAlignment(.center)
                    .padding(.horizontal, 16).padding(.vertical, 11)
                    .background(Color(white: 0.36).opacity(0.94), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: .black.opacity(0.35), radius: 10, y: 3)
                    .frame(width: min(300, right - left)).position(x: (left + right) / 2, y: full.height * 0.40)
                    .transition(.opacity)
            }
        }
        .frame(width: full.width, height: full.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }
}

/// Готовый снимок улетает в кнопку галереи
struct MainFlying: View {
    @ObservedObject var flow: MainFlow
    let layout: DecorLayout

    var body: some View {
        if let img = flow.flying {
            let w = layout.scene.width * 0.8, end = layout.deck.gallery, shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
            Image(uiImage: img).resizable().scaledToFit()
                .frame(width: w, height: w / 0.6)
                .clipShape(shape)
                .overlay(shape.stroke(.white, lineWidth: 5))
                .shadow(color: .black.opacity(0.25), radius: 14, y: 6)
                .scaleEffect(flow.landed ? 0.06 : 1).opacity(flow.landed ? 0.2 : 1)
                .position(flow.landed ? end : CGPoint(x: layout.scene.midX, y: layout.scene.midY))
                .allowsHitTesting(false)
        }
    }
}
