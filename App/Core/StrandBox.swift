import Foundation

/// Где на сцене стоит маленький холст линии: у каждой гирлянды, мишуры и пачки рисунков — свой, а не один на всю сцену
enum StrandBox {
    /// насколько рисунок выходит за саму линию (доли ширины сцены)
    struct Reach: Equatable, Sendable { var side = 0.0, up = 0.0, down = 0.0 }

    /// точки от первой точки: у передвинутой линии они те же, поэтому холст не перерисовывается
    static func relative(_ path: [Int]) -> [Int] {
        guard path.count >= 2 else { return [] }
        return path.indices.map { path[$0] - path[$0 % 2] }
    }

    /// та же ли линия. Сдвиг округляет каждую точку отдельно — расхождение на единицу (1/2000 ширины) не в счёт
    static func same(_ a: [Int], _ b: [Int]) -> Bool { a.count == b.count && zip(a, b).allSatisfy { abs($0 - $1) <= 1 } }

    /// glow — вместе со свечением лампочек
    static func reach(_ e: Catalog.Entry, glow: Bool = false) -> Reach {
        if let t = e.tile, t.count == 2 {
            // пышные проходы выше и наискось; искры чуть выходят за край
            let r = slice(height: t[1] * StrandSpec.fluffTall, axis: 0.5, step: StrandSpec.tinselSlice, unit: StrandSpec.tinselScale), d = 0.004
            return Reach(side: r.side + d, up: r.up + d, down: r.down + d)
        }
        guard let l = e.light, l.wire.count == 2, l.step > 0 else { return Reach() }
        let unit = StrandSpec.bulbSize / l.step, lean = sin(.pi / 2 * 0.3)
        var r = slice(height: l.wire[1], axis: l.wireY, step: StrandSpec.wireSlice, unit: unit)
        for b in l.bulbs {
            let w = b.w * unit, h = b.h * unit, half = max(b.ax, 1 - b.ax) * w
            r.side = max(r.side, half + max(b.ay, 1 - b.ay) * h * lean)
            r.up = max(r.up, b.ay * h + half * lean)
            r.down = max(r.down, (1 - b.ay) * h + half * lean)
            guard glow else { continue }
            // круг света — вокруг середины лампочки
            let light = max(w, h) * StrandSpec.halo, dx = abs(0.5 - b.ax) * w, dy = (0.5 - b.ay) * h
            r.side = max(r.side, light + dx + abs(dy) * lean)
            r.up = max(r.up, light + dx * lean - min(dy, dy * cos(.pi / 2 * 0.3)))
            r.down = max(r.down, light + dx * lean + max(dy, dy * cos(.pi / 2 * 0.3)))
        }
        return r
    }

    /// ломтик повёрнут вдоль линии как угодно и бывает растянут до полутора раз
    private static func slice(height: Double, axis: Double, step: Double, unit: Double) -> Reach {
        let w = (step * 1.1 * 1.45 + 3) * 1.5 / 2, h = height * max(axis, 1 - axis), r = (w * w + h * h).squareRoot() * unit
        return Reach(side: r, up: r, down: r)
    }

    /// рамка плавной линии с запасом, в точках сцены шириной width; края — по сетке grid (пиксель; у живой линии крупнее)
    static func frame(_ p: [LinePoint], _ r: Reach, width: CGFloat, grid: CGFloat) -> CGRect {
        guard let f = p.first, width > 0, grid > 0 else { return .zero }
        var a = f, b = f
        for q in p { a.x = min(a.x, q.x); a.y = min(a.y, q.y); b.x = max(b.x, q.x); b.y = max(b.y, q.y) }
        func low(_ v: Double) -> CGFloat { ((CGFloat(v) * width - 1) / grid).rounded(.down) * grid }
        func high(_ v: Double) -> CGFloat { ((CGFloat(v) * width + 1) / grid).rounded(.up) * grid }
        let x = low(a.x - r.side), y = low(a.y - r.up)
        return CGRect(x: x, y: y, width: high(b.x + r.side) - x, height: high(b.y + r.down) - y)
    }

    /// Группы линий, чьи рамки пересекаются: рамки групп друг друга не касаются, поэтому все вместе не больше сцены,
    /// а порядок и сложение света внутри группы — как на одном холсте
    static func groups(_ boxes: [CGRect]) -> [(box: CGRect, members: [Int])] {
        var out: [(box: CGRect, members: [Int])] = []
        for (n, b) in boxes.enumerated() where b.width > 0 && b.height > 0 {
            var one = (box: b, members: [n])
            while let i = out.firstIndex(where: { $0.box.intersects(one.box) }) {
                let o = out.remove(at: i)
                one = (o.box.union(one.box), o.members + one.members)
            }
            out.append(one)
        }
        return out.map { ($0.box, $0.members.sorted()) }
    }
}

/// Готовые линии рисовалки — пачками: добавили или стёрли одну — перерисовалась только её пачка
enum InkPack {
    /// В пачке около 6 линий. Граница — по номеру самой линии, поэтому вставка и ластик не сдвигают соседние пачки.
    /// Линий много — пачки вдвое крупнее, чтобы слоёв было около пяти и память не росла
    static func split(_ list: [Scribble]) -> [[Scribble]] {
        var size = 6
        while list.count > size * 5 { size *= 2 }
        var out: [[Scribble]] = [], cur: [Scribble] = []
        for s in list {
            cur.append(s)
            if ends(s.id, size) { out.append(cur); cur = [] }
        }
        if !cur.isEmpty { out.append(cur) }
        return out
    }

    private static func ends(_ id: UUID, _ size: Int) -> Bool { (Int(id.uuid.13) << 16 | Int(id.uuid.14) << 8 | Int(id.uuid.15)) % size == 0 }

    /// рамка пачки внутри сцены (точки); .zero — рисовать нечего
    static func frame(_ list: [Scribble], width: CGFloat, grid: CGFloat) -> CGRect {
        guard width > 0 else { return .zero }
        var all: CGRect?
        for s in list where s.path.count >= 2 {
            let r = s.brush.reach * s.factor / 393, one = StrandBox.frame(LinePath.smooth(LinePath.unpack(s.path), step: 0.006), .init(side: r, up: r, down: r), width: width, grid: grid)
            all = all?.union(one) ?? one
        }
        return all.map { StrandBox.inside($0, width: width) } ?? .zero
    }
}

extension StrandBox {
    /// запас по бокам сцены (доли её ширины)
    static let bleed: CGFloat = 0.12

    /// дальше запаса за краем сцены ничего не рисуется
    static func inside(_ r: CGRect, width: CGFloat) -> CGRect {
        let c = r.intersection(CGRect(x: -width * bleed, y: 0, width: width * (1 + bleed * 2), height: width / CGFloat(TreeShape.sceneAspect)))
        return c.isNull || c.width <= 0 || c.height <= 0 ? .zero : c
    }
}

extension Brush {
    /// насколько кисть с тенью выходит за линию (точки экрана шириной 393, размер 1): половина рисунка + полтора размытия тени
    var reach: Double {
        switch self {
        case .rainbow: return 18
        case .neon: return 26
        default: return 36
        }
    }
}

extension StrandSpec {
    /// ширина ломтика мишуры и провода (точки листа)
    static let tinselSlice = 12.0
    static let wireSlice = 9.0
    /// радиус свечения в размерах лампочки
    static let halo = 1.15
}
