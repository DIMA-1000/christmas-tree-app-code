import SwiftUI

/// Одна висящая игрушка. Сравнивает только себя: пока тащат соседнюю, эта не пересчитывается
struct ToyView: View, Equatable {
    let item: DecorItem
    let set: String
    let width: CGFloat
    /// под какую ширину сцены разбирать картинку
    let artWidth: CGFloat

    var body: some View {
        let side = CGFloat(item.width) * width
        Hanging(id: item.id) {
            // запас в четверть: в крупном показе та же картинка остаётся резкой
            ArtImage(path: ArtPath.hanging(item.art, set: set), points: CGFloat(item.width) * artWidth * 1.25, lift: true)
                .frame(width: side * Lift.scale, height: side * Lift.scale)
        }
        .modifier(Sway(reach: item.top ? 0 : 2.6, seed: item.id.seed))
        // наклон телефона: висит на петельке и тянется к низу
        .modifier(Lean(id: item.id, width: item.width, top: item.top))
        .rotationEffect(.radians(item.angle))
        .position(x: CGFloat(item.x) * width, y: CGFloat(item.y) * width / CGFloat(TreeShape.sceneAspect))
    }
}

/// Игрушка качается, когда её повесили или коснулись. Появилась вся ёлка сразу — качнутся только несколько десятков
private struct Hanging<C: View>: View {
    let id: UUID
    @ViewBuilder let content: C
    @Environment(\.accessibilityReduceMotion) private var calm
    @State private var swing = 0.0
    @State private var hung = false

    /// медленно, около пяти секунд: четыре качания, каждое меньше прежнего
    private func push() {
        withAnimation(.easeInOut(duration: 0.4)) { swing = 8 } completion: {
            withAnimation(.interpolatingSpring(stiffness: 25, damping: 1.4)) { swing = 0 }
        }
    }

    var body: some View {
        content
            .rotationEffect(.degrees(swing), anchor: .top)
            .onAppear {
                guard !calm, !hung else { return }
                hung = true
                guard Breeze.shared.mayHang() else { return }
                push()
            }
            // коснулись висящей — качнётся ещё раз
            .onReceive(Breeze.shared.nudge) { id in if id == self.id, !calm { push() } }
    }
}
