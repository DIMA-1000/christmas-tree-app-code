import CoreGraphics

/// Ёлка как можно крупнее (владелец 23.12, оба режима, все iPhone): ствол и подставка уходят под стеклянную полосу —
/// нижние ветки кончаются чуть выше стекла; верхушка — под верхним краем. Верхняя часть ёлки (до clearTo её высоты) под кнопки
/// не заходит, нижние ветки — могут: там не вешают (одиночный — SceneTouch: keysZone и rightLimit; «С друзьями» — clear(_:keep:))
enum TreeFit {
    /// до какой доли высоты ёлки (от макушки) ветки не заходят под кнопки keep
    static let clearTo = 0.4
    /// то же для «мягких» кнопок soft (высокий столбик снега у макушки): свободна только макушка, ниже кончики веток могут лежать под ним
    static let softTo = 0.22
    /// низ нижних веток над краем стекла
    static let glassGap: CGFloat = 3
    /// кончики веток — не дальше этого от края экрана
    static let edge: CGFloat = 2
    /// ось ёлки сдвигается от середины экрана не больше этой доли ширины
    static let drift: CGFloat = 0.04

    /// низ нижних веток, доля высоты сцены
    static func low(_ s: TreeShape) -> Double { s.top + (s.edges.last?.t ?? 1) * s.height }

    /// Палец чуть ниже нижних веток: до 8 pt (~2 мм), а не подставка или стеклянная панель.
    static let bottomTapSlop: CGFloat = 8

    /// Настоящий низ контура активной ёлки в её текущем месте (включая приближённый вид).
    static func branchFloor(_ s: TreeShape, in r: CGRect) -> CGFloat { r.minY + CGFloat(low(s)) * r.height }

    /// Обычное касание остаётся точно под пальцем. Чуть ниже хвои — на ближайший нижний ряд;
    /// дальше вниз или мимо нижнего контура не переносим украшение.
    static func bottomTap(_ p: CGPoint, shape s: TreeShape, in r: CGRect) -> CGPoint? {
        guard r.width > 0, r.height > 0, let last = s.edges.last else { return nil }
        let floor = branchFloor(s, in: r)
        if p.y <= floor { return p }
        guard p.y <= floor + bottomTapSlop else { return nil }
        let x = Double((p.x - r.minX) / r.width)
        let half = max(s.half(at: last.t), s.half(at: last.t - 0.08))
        guard abs(x - s.cx) <= half else { return nil }
        return CGPoint(x: p.x, y: floor)
    }

    /// Нижние ярусы: здесь край игрушки может свешиваться с хвои. Сама точка остаётся на видимой ветке.
    static func bottomBranch(_ p: CGPoint, shape s: TreeShape, in r: CGRect) -> Bool {
        guard r.width > 0, r.height > 0, s.height > 0, let last = s.edges.last else { return false }
        let y = Double((p.y - r.minY) / r.height), x = Double((p.x - r.minX) / r.width)
        let t = (y - s.top) / s.height
        return t >= last.t - 0.18 && p.y <= branchFloor(s, in: r) + 0.5 && s.contains(x: x, y: y, margin: 0)
    }

    /// верх верхушки, доля высоты сцены: та же верхушка, что вешается (ширина каталога 0,17 × DecorScale.big)
    static func crown(_ s: TreeShape) -> Double {
        min(s.tip.y, s.tip.y + TreeShape.topperSeat - 0.17 * DecorScale.big * TreeShape.sceneAspect)
    }

    /// самые дальние кончики веток (с обеих сторон от оси) от макушки до высоты y сцены r — в точках экрана
    static func span(_ s: TreeShape, in r: CGRect, to y: CGFloat) -> (left: CGFloat, right: CGFloat) {
        let t = min(1, (Double((y - r.minY) / max(1, r.height)) - s.top) / max(0.01, s.height))
        let far = [0] + (s.reach ?? s.edges.map(\.half)), i = min(far.count - 1, Int((max(0, t) * Double(far.count - 1)).rounded(.up)))
        let half = far[i] * s.width
        return (r.minX + CGFloat(s.cx - half) * r.width, r.minX + CGFloat(s.cx + half) * r.width)
    }

    /// место верхушки на экране
    static func topper(_ s: TreeShape, in r: CGRect) -> CGRect {
        let w = CGFloat(0.17 * DecorScale.big) * r.width
        return CGRect(x: r.minX + CGFloat(s.tip.x) * r.width - w / 2, y: r.minY + CGFloat(crown(s)) * r.height, width: w, height: w)
    }

    /// граница «верхней части» (доля part высоты ёлки): выше неё ветки под кнопки не заходят
    static func clearLine(_ s: TreeShape, in r: CGRect, part: Double = clearTo) -> CGFloat { r.minY + CGFloat(s.top + part * s.height) * r.height }

    /// ёлка на этом месте: кончики на экране, верхушка и верхние ветки не под кнопками keep, макушка не под soft
    static func fits(_ s: TreeShape, _ r: CGRect, size: CGSize, keep: [CGRect], soft: [CGRect] = []) -> Bool {
        let all = span(s, in: r, to: r.maxY)
        guard all.left >= edge - 0.5, all.right <= size.width - edge + 0.5 else { return false }
        return clear(s, r, keep, part: clearTo) && clear(s, r, soft, part: softTo)
    }

    private static func clear(_ s: TreeShape, _ r: CGRect, _ keep: [CGRect], part: Double) -> Bool {
        let tip = topper(s, in: r), line = clearLine(s, in: r, part: part)
        for k in keep where !k.isEmpty {
            if k.intersects(tip) { return false }
            // выше макушки веток нет (верхушку проверили), ниже границы — нижние ветки, им можно
            let y = min(k.maxY, line)
            guard k.minY < line, y > r.minY + CGFloat(s.top) * r.height else { continue }
            let b = span(s, in: r, to: y)
            if k.maxX > b.left - 2 && k.minX < b.right + 2 { return false }
        }
        return true
    }

    /// Сцена 3:5 для одной ёлки: как можно крупнее между up (верх верхушки) и glass (верх стеклянной полосы), ось посередине экрана,
    /// тесно — сдвиг не больше drift; не помещается — мельче. Ёлка стоит на стекле: уменьшаясь, опускается макушка, а не низ
    static func scene(_ s: TreeShape, size: CGSize, up: CGFloat, glass: CGFloat, keep: [CGRect], soft: [CGRect] = []) -> CGRect {
        let floor = glass - glassGap, lowF = CGFloat(low(s)), crownF = CGFloat(crown(s)), far = CGFloat(max(0.1, s.far * s.width))
        let tall = max(60, floor - up) / max(0.1, lowF - crownF) * CGFloat(TreeShape.sceneAspect)
        let wide = (size.width - edge * 2) / (far * 2)
        var w = min(tall, wide).rounded(.down)
        func at(_ w: CGFloat, _ dx: CGFloat) -> CGRect {
            let h = w / CGFloat(TreeShape.sceneAspect)
            return CGRect(x: (size.width / 2 + dx - CGFloat(s.cx) * w).rounded(), y: (floor - lowF * h).rounded(), width: w, height: h)
        }
        let most = (size.width * drift).rounded()
        let shifts = [CGFloat(0)] + stride(from: CGFloat(2), through: most, by: 2).flatMap { [-$0, $0] }
        while w > 60 {
            for dx in shifts where fits(s, at(w, dx), size: size, keep: keep, soft: soft) { return at(w, dx) }
            w -= 1
        }
        return at(w, 0)
    }

    /// квадрат игрушки r (точки экрана) не под кнопками: туда не вешают
    static func clear(_ r: CGRect, keep: [CGRect]) -> Bool { !keep.contains { $0.intersects(r) } }
}
