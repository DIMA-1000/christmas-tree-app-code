import Foundation

/// Какой предмет под пальцем. Точки — в координатах окна сцены
enum HitTest {
    /// мелкая игрушка ловится не меньше чем 30 pt; та, что уже в пунктире, — 48 pt: её легко тащить
    static let least: CGFloat = 30, chosen: CGFloat = 48

    /// Из тех, чья картинка под пальцем, — ближайшая к нему (поровну — верхняя). Просвет между игрушками — nil.
    /// selected — вещь в пунктире: в своей широкой зоне она главнее соседей
    static func item(at p: CGPoint, in items: [DecorItem], size: CGSize, selected: UUID? = nil) -> UUID? {
        if let id = selected, let i = items.first(where: { $0.id == id }), distance(p, i, size, least: chosen) != nil { return id }
        var best: UUID?, near = CGFloat.infinity
        for i in items.reversed() { if let d = distance(p, i, size, least: least), d < near { near = d; best = i.id } }
        return best
    }

    /// от пальца до середины вещи; nil — палец мимо картинки. Углы квадрата срезаны: у игрушек там пусто
    private static func distance(_ p: CGPoint, _ i: DecorItem, _ size: CGSize, least: CGFloat) -> CGFloat? {
        let half = max(least, CGFloat(i.width) * size.width) / 2
        let dx = p.x - CGFloat(i.x) * size.width, dy = p.y - CGFloat(i.y) * size.height
        let c = CGFloat(cos(-i.angle)), s = CGFloat(sin(-i.angle))
        let rx = abs(dx * c - dy * s), ry = abs(dx * s + dy * c)
        return rx <= half && ry <= half && rx + ry <= half * 1.5 ? (dx * dx + dy * dy).squareRoot() : nil
    }

    /// гирлянда или мишура под пальцем: ближайшая, не дальше 18 pt. shape — ёлка: р8, вертикальная мишура лежит ярусами (StrandForm.parts)
    static func strand(at p: CGPoint, in list: [Strand], width: CGFloat, shape: TreeShape? = nil) -> UUID? {
        let q = LinePoint(x: Double(p.x / width), y: Double(p.y / width))
        func parts(_ s: Strand) -> [[LinePoint]] { shape.map { StrandForm.parts(s.path, kind: s.kind, shape: $0) } ?? [LinePath.unpack(s.path)] }
        let near = list.map { s in (s.id, parts(s).map { LinePath.distance(q, to: LinePath.smooth($0, step: 0.03)) }.min() ?? .infinity) }.min { $0.1 < $1.1 }
        return near.flatMap { $0.1 <= 18 / Double(width) ? $0.0 : nil }
    }

    /// поворот «прилипает» к ровному положению в пределах 4°
    static func snapped(_ angle: Double) -> Double {
        let full = 2 * Double.pi
        var a = angle.truncatingRemainder(dividingBy: full)
        if a > .pi { a -= full } else if a < -.pi { a += full }
        return abs(a) < 4 * .pi / 180 ? 0 : a
    }
}
