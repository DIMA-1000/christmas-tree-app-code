import SwiftUI

/// Объёмное розовое сердце с маленьким золотым замочком (р7)
struct HeartLock: View {
    let side: CGFloat

    var body: some View {
        ZStack {
            // светлый кант: такое же сердце чуть больше
            heart(side).foregroundStyle(LinearGradient(colors: [.white.opacity(0.95), Theme.dusty], startPoint: .top, endPoint: .bottom))
                .shadow(color: .black.opacity(0.4), radius: side * 0.08, y: side * 0.04)
            heart(side - 3).foregroundStyle(LinearGradient(colors: [Theme.dusty, Theme.deepPink], startPoint: UnitPoint(x: 0.15, y: 0), endPoint: UnitPoint(x: 0.85, y: 1)))
            // мягкий блик слева вверху
            heart(side - 3).foregroundStyle(RadialGradient(colors: [.white.opacity(0.5), .clear], center: UnitPoint(x: 0.27, y: 0.24), startRadius: 0, endRadius: side * 0.36))
            // р7 (13б): золотой замочек владельца вместо системного — небольшой, целиком внутри сердца, левее и ниже середины
            GoldLock(height: (side * 0.3).rounded()).position(x: side * 0.42, y: side * 0.5)
        }
        .frame(width: side, height: side)
    }

    private func heart(_ w: CGFloat) -> some View { Image(systemName: "heart.fill").resizable().scaledToFit().frame(width: w, height: w) }
}

/// Сердечко слева у середины особенной ёлки. Покупку слушает только оно: купили — исчезает сразу
struct TreeLock: View {
    let tree: Catalog.Tree
    let side: CGFloat
    /// середина сердечка в координатах сцены
    let point: CGPoint
    let action: () -> Void
    @ObservedObject private var shop = Shop.shared

    var body: some View {
        ZStack {
            if tree.extra == true, !shop.paid {
                Button(action: action) { HeartLock(side: side).contentShape(Circle()) }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel([name, L("tree.locked")].compactMap { $0 }.joined(separator: ", ")).accessibilityIdentifier("tree.lock")
                    .position(point)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: shop.paid)
    }

    /// имена не переводятся
    private var name: String? {
        switch tree.id {
        case "pinksnow": "Pink Snow"
        case "white": "Crystal Idol"
        case "candy": "Candy Idol"
        default: nil
        }
    }
}
