import SwiftUI

/// Пунктир вокруг выбранной вещи и ✕ у неё. Едет вместе с вещью, остальной экран не трогает
struct SelectionFrame: View {
    @ObservedObject var model: EditorModel
    @ObservedObject var box: SceneBox
    let size: CGSize
    /// правая граница на этой высоте сцены (лента)
    let rightLimit: (CGFloat) -> CGFloat
    /// украшение «в руке»: ✕ его не закрывает
    let hand: CGRect
    /// палец держит вещь: ✕ спрятан
    let held: Bool
    let lang: String

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let id = model.selected {
                if let i = box.state.items.first(where: { $0.id == id }) { frame(area(i), i.angle) }
                else if let s = box.state.strands.first(where: { $0.id == id }) { frame(area(s), 0) }
            }
        }
        .frame(width: size.width, height: size.height)
        .accessibilityElement(children: .contain)
    }

    private func area(_ i: DecorItem) -> CGRect {
        // мелкой игрушке — тесная рамка: соседей видно
        let side = max(36, CGFloat(i.width) * size.width)
        return CGRect(x: CGFloat(i.x) * size.width - side / 2, y: CGFloat(i.y) * size.height - side / 2, width: side, height: side)
    }

    private func area(_ s: Strand) -> CGRect {
        // р8: рамка вокруг того, как линия лежит на ёлке (вертикальная мишура — ярусами)
        let p = StrandForm.parts(s.path, kind: s.kind, shape: model.catalog.shape(model.tree)).flatMap { $0 }, w = size.width
        let x0 = CGFloat(p.map(\.x).min() ?? 0) * w, x1 = CGFloat(p.map(\.x).max() ?? 0) * w
        let y0 = CGFloat(p.map(\.y).min() ?? 0) * w, y1 = CGFloat(p.map(\.y).max() ?? 0) * w
        return CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0).insetBy(dx: -14, dy: -18)
    }

    /// место ✕: правый верхний угол, у самой ленты и у украшения «в руке» — левый; саму вещь не закрывает
    private func cross(_ r: CGRect) -> CGPoint {
        let right = r.maxX + 7, left = r.minX - 7, limit = rightLimit(r.minY - 27) - 18
        let y = min(size.height - 20, max(20, r.minY - 7)), near = CGRect(x: right - 20, y: y - 20, width: 40, height: 40).intersects(hand)
        return CGPoint(x: (right > limit || near) && left >= 20 ? min(limit, left) : min(limit, max(20, right)), y: y)
    }

    private func frame(_ r: CGRect, _ angle: Double) -> some View {
        ZStack(alignment: .topLeading) {
            Dashes().frame(width: r.width, height: r.height).rotationEffect(.radians(angle)).position(x: r.midX, y: r.midY).allowsHitTesting(false)
            // ✕ — снаружи правого верхнего угла, чтобы вещь было удобно держать
            if !held {
                Button { Haptics.tap(); model.removeSelected() } label: {
                    Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).foregroundStyle(.white)
                        .frame(width: 20, height: 20).background(Theme.light.remove, in: Circle())
                        .overlay(Circle().strokeBorder(.white, lineWidth: 1))
                        .frame(width: 40, height: 40).contentShape(Circle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel(L("remove"))
                .position(cross(r))
            }
        }
        .frame(width: size.width, height: size.height)
        .transition(.opacity)
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: L("a11y.left")) { nudge(-0.03, 0) }
        .accessibilityAction(named: L("a11y.right")) { nudge(0.03, 0) }
        .accessibilityAction(named: L("a11y.up")) { nudge(0, -0.02) }
        .accessibilityAction(named: L("a11y.down")) { nudge(0, 0.02) }
    }

    private func nudge(_ dx: Double, _ dy: Double) {
        guard let id = model.selected else { return }
        model.begin(); model.move(id) { $0.x += dx; $0.y += dy }; model.end()
    }
}
