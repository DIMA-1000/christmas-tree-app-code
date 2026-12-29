import Foundation

/// р8 (владелец 24.12): мишура сама сплошная и насыщенная, а местами её пересекает настоящая веточка ёлки — чётким контуром,
/// «как будто мишура вырезана по форме веточки». Веточки вырезаны из картинки ёлки заранее (tools/branch_map.py, лист <id>_front),
/// здесь — какие из них лягут поверх этой линии: только те, что заходят на полосу снаружи (продолжают ёлку за краем мишуры,
/// а не висят островком посередине), по одной вдоль линии с промежутками — веточки закрывают примерно пятую-треть длины, не вуаль.
/// Только из точек линии и карты ёлки — на экране, в снимке, в ролике и у каждого друга одинаково. Чистый расчёт
enum TwigPick {
    /// веточка заходит на полосу не меньше этой доли толщины и выходит за край (дальше этой доли полутолщины от середины).
    /// Проверяющий р8: poke больше 1 — рамка веточки выходит ЗА видимый край фольги (с пышными прядями), иначе треть веточек
    /// оказывались островками целиком внутри мишуры (зелёное пятно посреди полосы, «дырка»)
    static let depth = 0.35, poke = 1.1
    /// вдоль линии веточка не длиннее (толщин полосы); промежуток до следующей — от gap.0 до gap.0 + gap.1 толщин (у каждой веточки свой)
    static let along = 1.6, gap = (0.9, 1.5)
    /// толщина для промежутков не меньше этого (ширины сцены): у тонкого провода гирлянды веточки тоже не гуще
    static let thinnest = 0.03

    /// рамка веточки на сцене (ширины сцены, как точки линии) и её кусочек в листе (точки листа)
    struct Twig: Equatable, Sendable {
        var x0, y0, x1, y1: Double
        /// кусочек в листе: x, y, ширина, высота
        var sx, sy, sw, sh: Int
    }

    /// веточки ёлки на сцене; нет карты — нет веточек
    static func twigs(_ shape: TreeShape) -> [Twig] {
        guard let list = shape.branches?.twigs else { return [] }
        let p = shape.picture
        return list.compactMap { t in
            guard t.count == 8, t[6] > 0, t[7] > 0 else { return nil }
            return Twig(x0: p.x + Double(t[0]) / 10000 * p.w, y0: p.y + Double(t[1]) / 10000 * p.h,
                        x1: p.x + Double(t[2]) / 10000 * p.w, y1: p.y + Double(t[3]) / 10000 * p.h, sx: t[4], sy: t[5], sw: t[6], sh: t[7])
        }
    }

    /// у каждой веточки свой промежуток — постоянный (не hashValue): одинаково на всех телефонах
    static func jitter(_ k: Int) -> Double { Double((UInt64(max(0, k)) &* 2_654_435_761) % 4_294_967_296) / 4_294_967_296 }

    /// какие веточки (номера в twigs) лягут на линию walk (точки с волной) полутолщины half (ширины сцены), по порядку вдоль линии
    static func pick(_ walk: LineWalk, half: Double, twigs: [Twig]) -> [Int] {
        let p = walk.points, len = walk.length
        guard p.count > 1, len > 0, half > 0, half.isFinite, !twigs.isEmpty else { return [] }
        var sums = [0.0]
        sums.reserveCapacity(p.count)
        for (a, b) in zip(p, p.dropFirst()) { sums.append(sums[sums.count - 1] + a.distance(b)) }
        var lo = p[0], hi = p[0]
        for q in p { lo.x = min(lo.x, q.x); lo.y = min(lo.y, q.y); hi.x = max(hi.x, q.x); hi.y = max(hi.y, q.y) }
        let unit = max(half * 2, thinnest)
        var found: [(s0: Double, s1: Double, k: Int)] = []
        for (k, t) in twigs.enumerated() where t.x1 >= lo.x - half && t.x0 <= hi.x + half && t.y1 >= lo.y - half && t.y0 <= hi.y + half {
            // ближайшая точка линии к середине веточки и направление линии там
            let c = LinePoint(x: (t.x0 + t.x1) / 2, y: (t.y0 + t.y1) / 2)
            var j = 0, best = Double.infinity
            for (i, q) in p.enumerated() { let d = q.distance(c); if d < best { best = d; j = i } }
            let a = p[max(0, j - 1)], b = p[min(p.count - 1, j + 1)], ang = atan2(b.y - a.y, b.x - a.x)
            let tx = cos(ang), ty = sin(ang)
            var n0 = Double.infinity, n1 = -Double.infinity, s0 = Double.infinity, s1 = -Double.infinity
            for (x, y) in [(t.x0, t.y0), (t.x1, t.y0), (t.x0, t.y1), (t.x1, t.y1)] {
                let dx = x - p[j].x, dy = y - p[j].y, n = -ty * dx + tx * dy, s = tx * dx + ty * dy
                n0 = min(n0, n); n1 = max(n1, n); s0 = min(s0, s); s1 = max(s1, s)
            }
            // заходит на полосу, выходит за её край, не длинная вдоль и не у самого конца
            guard min(n1, half) - max(n0, -half) >= depth * 2 * half, n0 < -poke * half || n1 > poke * half,
                  s1 - s0 <= along * unit, sums[j] + s0 >= half, sums[j] + s1 <= len - half else { continue }
            found.append((sums[j] + s0, sums[j] + s1, k))
        }
        found.sort { $0.s0 != $1.s0 ? $0.s0 < $1.s0 : $0.k < $1.k }
        var out: [Int] = [], end = -Double.infinity
        for f in found where f.s0 >= end + unit * (gap.0 + gap.1 * jitter(f.k)) {
            out.append(f.k)
            end = f.s1
        }
        return out
    }
}
