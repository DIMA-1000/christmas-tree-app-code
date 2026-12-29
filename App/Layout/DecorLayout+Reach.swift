import CoreGraphics

/// touch (р6): ёлка крупнее — нижние ветки заходят под кнопки соседних ёлок и подставка уходит под стекло. Там не вешают:
/// украшение возвращается, короткая вибрация. Серым это не рисуется — место не занято, просто недоступно
extension DecorLayout {
    /// где ловят палец кнопки соседних ёлок (точки экрана)
    var treeKeyZones: [CGRect] {
        [prevTree, nextTree].map { CGRect(x: $0.x - treeZone.width / 2, y: $0.y - treeZone.height / 2, width: treeZone.width, height: treeZone.height) }
    }

    /// квадрат игрушки toy (точки экрана) здесь можно повесить: не под кнопками соседних ёлок и не ниже верха стеклянной полосы
    func reachable(_ toy: CGRect) -> Bool { toy.maxY <= keysTop + 0.5 && TreeFit.clear(toy, keep: treeKeyZones) }

    /// Ручное размещение: открытая часть нижних веток доступна, даже если край игрушки
    /// пересечёт кнопку или стекло. Центр не попадает в реальные зоны кнопок и не уходит ниже хвои.
    func reachable(_ toy: CGRect, on shape: TreeShape) -> Bool {
        let c = CGPoint(x: toy.midX, y: toy.midY), r = stage
        guard c.x >= 0, c.x <= size.width, c.y <= keysTop + 0.5, c.y <= TreeFit.branchFloor(shape, in: r) + 0.5,
              !treeKeyZones.contains(where: { $0.contains(c) }),
              !keysZones.contains(where: { $0.contains(c) }), !rail.contains(c) else { return false }
        return reachable(toy) || TreeFit.bottomBranch(c, shape: shape, in: r)
    }

    /// то же в долях сцены r: x — ширины, y — высоты, w — ширина игрушки
    func reachable(x: Double, y: Double, width w: Double, in r: CGRect) -> Bool {
        let half = CGFloat(w) * r.width / 2, c = CGPoint(x: r.minX + CGFloat(x) * r.width, y: r.minY + CGFloat(y) * r.height)
        return reachable(CGRect(x: c.x - half, y: c.y - half, width: half * 2, height: half * 2))
    }

    /// проверка для ёлки s на её месте сейчас (обычно или «близко»): Auto и касание карточки не сажают туда
    func reach(_ s: TreeShape, near: Bool) -> (Double, Double, Double) -> Bool {
        let r = stage(s, near: near)
        return { x, y, w in reachable(x: x, y: y, width: w, in: r) }
    }
}
