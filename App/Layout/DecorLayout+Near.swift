import CoreGraphics

/// Раскладка главного экрана: ёлка-фото крупно (near) — где встаёт сцена и куда можно вешать
extension DecorLayout {
    // MARK: ёлка-фото крупно: как только начали украшать, она плавно вырастает до ширины экрана
    /// во сколько раз ширина ёлки больше экрана: кончики нижних веток по бокам чуть срезаны
    static let nearSpan: CGFloat = 1.1

    /// место сцены, когда ёлку украшают крупно (только у ёлки-фото; у остальных — обычное). Низ ёлки остаётся на линии,
    /// ось посередине экрана или чуть левее (справа лента и украшение «в руке»); верхушка под строкой часов и не под «в руке», ветки не под ним и не под кнопками слева.
    /// На низких экранах (SE) ёлку ограничивает высота: крупнее, но не во всю ширину
    func near(_ s: TreeShape) -> CGRect {
        guard s.photo != nil, s.width > 0 else { return scene }
        // считается один раз на экран и ёлку: перерисовки (палец, мигание) берут готовое
        if let hit = Self.nearMemo.first(where: { $0.layout == self && $0.shape == s }) { return hit.rect }
        let r = findNear(s)
        Self.nearMemo = Array(([(layout: self, shape: s, rect: r)] + Self.nearMemo).prefix(6))
        return r
    }

    private static var nearMemo: [(layout: DecorLayout, shape: TreeShape, rect: CGRect)] = []

    /// ёлка-фото крупно: игрушка шириной w (доля сцены) в точке x, y (доли сцены) целиком на экране, не под лентой справа и не под кнопками слева.
    /// Готовый наряд и Auto вешают только туда (п.19 проверки 22.12). nil — не крупно: можно везде
    func room(_ s: TreeShape) -> ((Double, Double, Double) -> Bool)? {
        let r = near(s)
        guard r != scene else { return nil }
        let L = looking(at: r), keys = keysZones, width = size.width, edge: CGFloat = 4
        return { x, y, w in
            let half = CGFloat(w) * r.width / 2, px = CGFloat(x) * r.width, py = CGFloat(y) * r.height
            let sx = r.minX + px, sy = r.minY + py
            guard sx - half >= edge, sx + half <= width - edge, px + half <= L.rightLimit(py - half) - edge else { return false }
            return !keys.contains { sx - half < $0.maxX && sy - half < $0.maxY }
        }
    }

    private func findNear(_ s: TreeShape) -> CGRect {
        let foot = scene.minY + CGFloat(s.bottom) * scene.height
        func at(_ k: CGFloat, _ dx: CGFloat) -> CGRect {
            let w = (scene.width * k).rounded(.down), h = w / 0.6
            return CGRect(x: (size.width / 2 - dx - CGFloat(s.cx) * w).rounded(), y: foot - CGFloat(s.bottom) * h, width: w, height: h)
        }
        var k = size.width * Self.nearSpan / (CGFloat(s.width) * scene.width)
        while k > 1 {
            for dx in stride(from: CGFloat(0), through: (size.width * 0.05).rounded(), by: 2) where roomy(s, at(k, dx)) { return at(k, dx) }
            k -= 0.005
        }
        return scene
    }

    /// ёлка-фото на этом месте ничему не мешает
    func roomy(_ s: TreeShape, _ r: CGRect) -> Bool {
        let L = looking(at: r), one = handOnScreen(pair: false).insetBy(dx: -4, dy: -4), two = handOnScreen(pair: true).insetBy(dx: -4, dy: -4)
        let crown = L.topper(s), snow = [sceneColumnRect.insetBy(dx: -4, dy: -4)]
        guard crown.minY >= (small ? top : top - 10), !crown.intersects(one), !crown.intersects(two), !snow.contains(where: { crown.intersects($0) }) else { return false }
        // р8: второй столбик (сохранить · убрать всё · шаг назад) — крупно ветки под него не заходят
        let keys = keyColumnZone
        guard L.branches(s, to: keys.maxY).left >= keys.maxX - 10, !crown.intersects(keys) else { return false }
        return L.branches(s, to: one.maxY).right <= one.minX && L.branches(s, to: two.maxY).right <= two.minX && L.branches(s, to: crownZone.maxY).left + card * 0.25 >= crownZone.maxX
    }

    /// какое место у сцены этой ёлки: крупно — только у ёлки-фото, когда её начали украшать
    func stage(_ s: TreeShape, near on: Bool) -> CGRect { on ? near(s) : scene }
}
