import Foundation

/// Линия пальца. Точки — в ширинах сцены (и x, и y), поэтому длины и углы честные
struct LinePoint: Equatable, Sendable {
    var x: Double
    var y: Double
    func distance(_ b: LinePoint) -> Double { ((x - b.x) * (x - b.x) + (y - b.y) * (y - b.y)).squareRoot() }
}

enum LinePath {
    /// точность хранения: 1/2000 ширины сцены
    static let unit = 2000.0

    static func pack(_ p: [LinePoint]) -> [Int] { p.flatMap { [Int(($0.x * unit).rounded()), Int(($0.y * unit).rounded())] } }

    static func unpack(_ a: [Int]) -> [LinePoint] {
        stride(from: 0, to: a.count - 1, by: 2).map { LinePoint(x: Double(a[$0]) / unit, y: Double(a[$0 + 1]) / unit) }
    }

    static func length(_ p: [LinePoint]) -> Double { zip(p, p.dropFirst()).reduce(0) { $0 + $1.0.distance($1.1) } }

    /// оставить только нужные точки (Рамер — Дуглас — Пекер): линия та же, а места в истории почти не занимает
    static func simplify(_ p: [LinePoint], eps: Double) -> [LinePoint] {
        guard p.count > 2 else { return p }
        var keep = [Bool](repeating: false, count: p.count)
        keep[0] = true; keep[p.count - 1] = true
        var stack = [(0, p.count - 1)]
        while let (a, b) = stack.popLast() {
            guard b - a > 1 else { continue }
            let dx = p[b].x - p[a].x, dy = p[b].y - p[a].y, l = (dx * dx + dy * dy).squareRoot()
            var far = a, best = 0.0
            for i in (a + 1)..<b {
                let d = l < 1e-9 ? p[i].distance(p[a]) : abs(dy * (p[i].x - p[a].x) - dx * (p[i].y - p[a].y)) / l
                if d > best { best = d; far = i }
            }
            if best > eps { keep[far] = true; stack.append((a, far)); stack.append((far, b)) }
        }
        return zip(p, keep).filter(\.1).map(\.0)
    }

    /// линия под пальцем: лишние точки убираются только из нового хвоста (с номера from), начало уже чистое и не «плывёт»
    static func thinned(_ p: [LinePoint], from: Int, eps: Double) -> [LinePoint] {
        guard p.indices.contains(from) else { return p }
        return Array(p[..<from]) + simplify(Array(p[from...]), eps: eps)
    }

    /// плавная кривая через все точки (Кэтмелл — Ром)
    static func smooth(_ p: [LinePoint], step: Double = 0.008) -> [LinePoint] {
        guard p.count > 2 else { return p }
        var out = [p[0]]
        for i in 0..<(p.count - 1) {
            let a = p[max(0, i - 1)], b = p[i], c = p[i + 1], d = p[min(p.count - 1, i + 2)]
            let n = min(60, max(1, Int((b.distance(c) / step).rounded(.up))))
            // касательные короче отрезка: на резких углах кривая не делает петель
            let l = b.distance(c)
            func tangent(_ u: LinePoint, _ v: LinePoint) -> LinePoint {
                let t = LinePoint(x: (v.x - u.x) / 2, y: (v.y - u.y) / 2), m = (t.x * t.x + t.y * t.y).squareRoot()
                let k = m > l ? l / m : 1
                return LinePoint(x: t.x * k, y: t.y * k)
            }
            let m0 = tangent(a, c), m1 = tangent(b, d)
            for j in 1...n {
                let t = Double(j) / Double(n), t2 = t * t, t3 = t2 * t
                let h0 = 2 * t3 - 3 * t2 + 1, h1 = t3 - 2 * t2 + t, h2 = 3 * t2 - 2 * t3, h3 = t3 - t2
                out.append(LinePoint(x: h0 * b.x + h1 * m0.x + h2 * c.x + h3 * m1.x, y: h0 * b.y + h1 * m0.y + h2 * c.y + h3 * m1.y))
            }
        }
        return out
    }

    /// обрезать по длине
    static func clipped(_ p: [LinePoint], to limit: Double) -> [LinePoint] {
        var left = limit
        var out: [LinePoint] = []
        for q in p {
            guard let last = out.last else { out.append(q); continue }
            let d = last.distance(q)
            if d >= left {
                if d > 1e-9 { out.append(LinePoint(x: last.x + (q.x - last.x) * left / d, y: last.y + (q.y - last.y) * left / d)) }
                return out
            }
            left -= d
            out.append(q)
        }
        return out
    }

    /// линия готова к хранению: короче предела, без лишних точек, слева направо (лампочки не окажутся вверх ногами)
    static func finished(_ p: [LinePoint], limit: Double) -> [Int] {
        var s = simplify(clipped(p, to: limit), eps: 0.004)
        if let a = s.first, let b = s.last, a.x > b.x { s.reverse() }
        return pack(s)
    }

    /// р8: не больше most чисел (точки × 2) — сервер «С друзьями» принимает путь до 200 чисел (MAX_PATH). Длинная извилистая линия
    /// теряет лишь самые мелкие изгибы (точность растёт по шагам), концы и порядок те же
    static func capped(_ a: [Int], most: Int) -> [Int] {
        guard a.count > most, most >= 4 else { return a }
        let p = unpack(a)
        var eps = 0.004, out = a
        while out.count > most, eps < 0.1 { eps *= 1.4; out = pack(simplify(p, eps: eps)) }
        guard out.count > most else { return out }
        // на всякий случай: равномерно через точку, концы на месте
        let q = unpack(out), n = most / 2
        return pack((0..<n).map { q[Int((Double($0) * Double(q.count - 1) / Double(n - 1)).rounded())] })
    }

    /// расстояние от точки до линии
    static func distance(_ q: LinePoint, to p: [LinePoint]) -> Double {
        guard p.count > 1 else { return p.first?.distance(q) ?? .infinity }
        return zip(p, p.dropFirst()).map { a, b -> Double in
            let dx = b.x - a.x, dy = b.y - a.y, l = dx * dx + dy * dy
            let t = l < 1e-12 ? 0 : min(1, max(0, ((q.x - a.x) * dx + (q.y - a.y) * dy) / l))
            return q.distance(LinePoint(x: a.x + dx * t, y: a.y + dy * t))
        }.min() ?? .infinity
    }
}
