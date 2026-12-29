import Foundation

/// Нарисованные на ёлке-фото шары и бант: игрушки, пары и сердечки туда не встают, гирлянды и мишура там не идут.
/// В каталоге (avoid) — круг [x, y, r] или многоугольник [x1, y1, x2, y2, …] в долях рамки ёлки, r — в её ширинах.
/// Здесь всё переводится в ширины сцены по обеим осям (как у линий пальца): расстояния честные
extension TreeShape {
    /// круг (points пусто) или многоугольник; lo и hi — рамка вокруг: дальние места отбрасываются сразу
    struct Zone: Equatable, Sendable {
        var center = LinePoint(x: 0, y: 0)
        var radius = 0.0
        var points: [LinePoint] = []
        var lo = LinePoint(x: 0, y: 0)
        var hi = LinePoint(x: 0, y: 0)

        static func circle(_ c: LinePoint, _ r: Double) -> Zone { Zone(center: c, radius: r, lo: LinePoint(x: c.x - r, y: c.y - r), hi: LinePoint(x: c.x + r, y: c.y + r)) }
        static func poly(_ p: [LinePoint]) -> Zone {
            Zone(points: p, lo: LinePoint(x: p.map(\.x).min() ?? 0, y: p.map(\.y).min() ?? 0), hi: LinePoint(x: p.map(\.x).max() ?? 0, y: p.map(\.y).max() ?? 0))
        }

        /// дальше pad от рамки — точно мимо
        func far(_ p: LinePoint, _ pad: Double) -> Bool { p.x < lo.x - pad || p.x > hi.x + pad || p.y < lo.y - pad || p.y > hi.y + pad }

        /// точка ближе pad или внутри: без корней и лишних массивов — места для 300 игрушек считаются быстро
        func hits(_ p: LinePoint, _ pad: Double) -> Bool {
            if far(p, pad) { return false }
            if points.isEmpty { let dx = p.x - center.x, dy = p.y - center.y, r = radius + pad; return dx * dx + dy * dy < r * r }
            if TreeShape.inside(p, points) { return true }
            let q = pad * pad
            var a = points[points.count - 1]
            for b in points {
                let dx = b.x - a.x, dy = b.y - a.y, l = dx * dx + dy * dy
                let t = l < 1e-12 ? 0 : min(1, max(0, ((p.x - a.x) * dx + (p.y - a.y) * dy) / l))
                let ex = a.x + dx * t - p.x, ey = a.y + dy * t - p.y
                if ex * ex + ey * ey < q { return true }
                a = b
            }
            return false
        }
    }

    /// насколько середина игрушки держится от края шара (доли ширины игрушки): край игрушки может чуть зайти, сам шар открыт
    static let toyPad = 0.42
    /// гирлянда и мишура обходят шар и бант с таким запасом (ширины сцены): лампочки висят ниже провода
    static let linePad = 0.018

    /// точка рамки ёлки (доли картинки) в ширинах сцены
    private func at(_ u: Double, _ v: Double) -> LinePoint { LinePoint(x: cx + (u - 0.5) * width, y: (top + v * height) / Self.sceneAspect) }

    var zones: [Zone] {
        (avoid ?? []).compactMap { z in
            if z.count == 3 { return .circle(at(z[0], z[1]), z[2] * width) }
            guard z.count >= 6 else { return nil }
            return .poly(stride(from: 0, to: z.count - 1, by: 2).map { at(z[$0], z[$0 + 1]) })
        }
    }

    /// расстояние до места: внутри — со знаком минус
    static func gap(_ p: LinePoint, _ z: Zone) -> Double {
        guard !z.points.isEmpty else { return p.distance(z.center) - z.radius }
        let d = LinePath.distance(p, to: z.points + [z.points[0]])
        return inside(p, z.points) ? -d : d
    }

    static func inside(_ p: LinePoint, _ list: [LinePoint]) -> Bool {
        var on = false, j = list.count - 1
        for i in list.indices {
            let a = list[i], b = list[j]
            if (a.y > p.y) != (b.y > p.y), p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x { on.toggle() }
            j = i
        }
        return on
    }

    /// точка сцены (x — доли ширины, y — доли высоты) ближе pad к шару или банту
    func blocked(x: Double, y: Double, pad: Double = 0) -> Bool { blocked(LinePoint(x: x, y: y / Self.sceneAspect), pad: pad, zones) }

    func blocked(_ p: LinePoint, pad: Double, _ list: [Zone]) -> Bool { list.contains { $0.hits(p, pad) } }

    /// ближайшее свободное место: из шара — наружу от середины, из банта — к ближайшему краю, и ещё pad. nil — не нашлось
    func freed(x: Double, y: Double, pad: Double) -> UnitPoint2? {
        let list = zones
        var p = LinePoint(x: x, y: y / Self.sceneAspect)
        guard blocked(p, pad: pad, list) else { return UnitPoint2(x: x, y: y) }
        // шары у банта стоят рядом: вытолкнули из одного — проверяем снова
        let start = p
        for _ in 0..<6 {
            guard let z = list.min(by: { Self.gap(p, $0) < Self.gap(p, $1) }), Self.gap(p, z) < pad else { return UnitPoint2(x: p.x, y: p.y * Self.sceneAspect) }
            p = Self.away(p, from: z, pad: pad + 0.002)
        }
        if !blocked(p, pad: pad, list) { return UnitPoint2(x: p.x, y: p.y * Self.sceneAspect) }
        // между шаром и бантом тесно: ближайшее свободное место кругами вокруг пальца, на хвое
        for ring in 1...40 {
            let r = Double(ring) * pad * 0.25, n = max(12, ring * 4)
            for i in 0..<n {
                let a = Double(i) / Double(n) * 2 * .pi + .pi / 2, q = LinePoint(x: start.x + r * cos(a), y: start.y + r * sin(a))
                if !blocked(q, pad: pad, list), contains(x: q.x, y: q.y * Self.sceneAspect, margin: 0) { return UnitPoint2(x: q.x, y: q.y * Self.sceneAspect) }
            }
        }
        return nil
    }

    private static func away(_ p: LinePoint, from z: Zone, pad: Double) -> LinePoint {
        if z.points.isEmpty {
            let c = z.center, r = z.radius, d = p.distance(c), k = d < 1e-6 ? 1 : 1 / d
            // ровно в середине — вниз: игрушка висит под шаром, а не над ним
            let dx = d < 1e-6 ? 0 : (p.x - c.x) * k, dy = d < 1e-6 ? 1 : (p.y - c.y) * k
            return LinePoint(x: c.x + dx * (r + pad), y: c.y + dy * (r + pad))
        }
        let list = z.points
        // ближайшая точка края и направление наружу
        var best = list[0], least = Double.infinity
        for (a, b) in zip(list, list.dropFirst() + [list[0]]) {
            let dx = b.x - a.x, dy = b.y - a.y, l = dx * dx + dy * dy
            let t = l < 1e-12 ? 0 : min(1, max(0, ((p.x - a.x) * dx + (p.y - a.y) * dy) / l))
            let q = LinePoint(x: a.x + dx * t, y: a.y + dy * t), d = q.distance(p)
            if d < least { least = d; best = q }
        }
        let inn = inside(p, list), d = max(1e-6, least)
        var nx = (best.x - p.x) / d, ny = (best.y - p.y) / d
        if !inn { nx = -nx; ny = -ny }
        if least < 1e-6 { nx = 0; ny = 1 }
        return LinePoint(x: best.x + nx * pad, y: best.y + ny * pad)
    }

    /// линия пальца (ширины сцены) без кусков над шарами и бантом: остаются отрезки между ними
    func outside(_ line: [LinePoint], pad: Double = linePad) -> [[LinePoint]] {
        let list = zones
        guard !list.isEmpty, line.count > 1 else { return line.count > 1 ? [line] : [] }
        var out: [[LinePoint]] = [], run: [LinePoint] = []
        // шаг мельче лампочки: граница режется ровно
        for (k, (a, b)) in zip(line, line.dropFirst()).enumerated() {
            let n = max(1, Int((a.distance(b) / 0.004).rounded(.up)))
            for i in (k == 0 ? 0 : 1)...n {
                let t = Double(i) / Double(n), p = LinePoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
                if blocked(p, pad: pad, list) {
                    if run.count > 1 { out.append(run) }
                    run = []
                } else { run.append(p) }
            }
        }
        if run.count > 1 { out.append(run) }
        return out.map { LinePath.simplify($0, eps: 0.002) }
    }
}
