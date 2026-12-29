import Foundation

/// р8 (владелец 23.12): карта веток ёлки — где между ярусами просветы. Считает tools/branch_map.py по самой картинке ёлки,
/// лежит рядом с ней (Res/trees/<id>_branches.json), на телефоне ничего не измеряется
struct BranchMap: Codable, Equatable, Sendable {
    var version: Int
    /// столбиков по ширине картинки
    var cols: Int
    /// ярусов веток по высоте, шаг ярусов (доли высоты ёлки) и кончиков веток — для отчёта и проверок
    var tiers: Int
    var spacing: Double
    var tips: Int
    /// в каждом столбике — просветы между ярусами сверху вниз, доли высоты картинки × 10000
    var valleys: [[Int]]
    /// р8 (владелец 24.12): размер листа передних веточек (Res/trees/<id>_front) и картинки ёлки, точки: ширина, высота, ширина, высота
    var sheet: [Int]? = nil
    /// передние веточки: где на картинке (доли × 10000: x0, y0, x1, y1) и где их кусочек в листе (точки: x, y, ширина, высота) — TwigPick
    var twigs: [[Int]]? = nil

    static func load(_ url: URL) -> BranchMap? {
        guard let d = try? Data(contentsOf: url), let m = try? JSONDecoder().decode(BranchMap.self, from: d), m.cols > 0, m.valleys.count == m.cols else { return nil }
        return m
    }

    /// Притяжение к просвету в точке картинки (u, v — её доли): на сколько сдвинуть по высоте (доли высоты картинки).
    /// В самом просвете и ровно посередине между двумя — ноль, между ними — к ближнему; поэтому сдвиг везде плавный
    func pull(u: Double, v: Double) -> Double {
        guard u.isFinite, v.isFinite, u >= 0, u <= 1 else { return 0 }
        let c = u * Double(cols) - 0.5, i = max(0, min(cols - 1, Int(c.rounded(.down)))), j = min(cols - 1, i + 1)
        let f = max(0, min(1, c - Double(i)))
        return Self.pull(valleys[i], v) * (1 - f) + Self.pull(valleys[j], v) * f
    }

    private static func pull(_ col: [Int], _ v: Double) -> Double {
        guard let first = col.first, let last = col.last else { return 0 }
        func bend(_ dy: Double, _ h: Double) -> Double { h > 0 && abs(dy) < h ? dy * (1 - (dy / h) * (dy / h)) : 0 }
        let a0 = Double(first) / 10000, z = Double(last) / 10000
        let edge = col.count > 1 ? Double(col[1] - col[0]) / 20000 : 0.02
        if v <= a0 { return bend(a0 - v, edge) }
        if v >= z { return bend(z - v, col.count > 1 ? Double(col[col.count - 1] - col[col.count - 2]) / 20000 : 0.02) }
        for (a, b) in zip(col, col.dropFirst()) where v <= Double(b) / 10000 {
            let lo = Double(a) / 10000, hi = Double(b) / 10000, h = (hi - lo) / 2
            return v - lo < h ? bend(lo - v, h) : bend(hi - v, h)
        }
        return 0
    }

    /// ближайший к v просвет в столбике у u (доли картинки), не дальше reach; nil — нет
    func valley(u: Double, v: Double, reach: Double) -> Double? {
        guard u.isFinite, v.isFinite, u >= 0, u <= 1 else { return nil }
        let i = max(0, min(cols - 1, Int((u * Double(cols)).rounded(.down))))
        let best = valleys[i].map { Double($0) / 10000 }.min { abs($0 - v) < abs($1 - v) }
        return best.flatMap { abs($0 - v) <= reach ? $0 : nil }
    }
}

extension TreeShape {
    /// где картинка ёлки (у ёлки-фото — всё фото) на сцене; x, y, w, h — в ширинах сцены, как точки линии
    var picture: (x: Double, y: Double, w: Double, h: Double) {
        if let p = photoRect { return (Double(p.minX), Double(p.minY) / Self.sceneAspect, Double(p.width), Double(p.height) / Self.sceneAspect) }
        return (cx - width / 2, top / Self.sceneAspect, width, height / Self.sceneAspect)
    }
}

/// р8 (владелец 23.12): как гирлянда и мишура ложатся на ёлку. Линия хранится как провёл палец (и у сервера «С друзьями» тоже),
/// а рисуется по карте веток: мягкими волнами между ярусами — тянется к просвету под кончиками веток и чуть провисает между ними,
/// даже если провели ровно. Мишура почти вертикально не висит: она ложится тремя волнами на ярусах, которые прошёл палец.
/// Всё считается только из точек линии и карты ёлки (доли сцены) — на экране, в снимке, в ролике и у каждого друга одинаково. Чистый расчёт
enum StrandForm {
    /// шаг точек волны (ширины сцены)
    static let step = 0.004
    /// сила притяжения к просвету: мишура ложится глубже, провод гирлянды — мягче
    static func reach(_ kind: DecorKind) -> Double { kind == .tinsel ? 1.0 : 0.85 }
    /// сдвиг не больше этого (ширины сцены, мягко): волна небольшая, линия остаётся там, где её провели
    static let most = 0.017
    /// провисание между кончиками веток: высота и шаг (ширины сцены) — волна есть и там, где ярус ровный
    static let sag = 0.005, sagStep = 0.08
    /// сдвиги сглаживаются вдоль линии на столько (ширины сцены): волна плавная, без ступенек
    static let blur = 0.014
    /// мишура «почти вертикально»: выше ширины во столько раз
    static let upright = 1.6
    /// ярусов у вертикальной мишуры
    static let tiers = 3

    /// линия почти вертикальна (мишуре так нельзя)
    static func isUpright(_ p: [LinePoint]) -> Bool {
        guard let f = p.first else { return false }
        var a = f, b = f
        for q in p { a.x = min(a.x, q.x); a.y = min(a.y, q.y); b.x = max(b.x, q.x); b.y = max(b.y, q.y) }
        return b.y - a.y >= 0.06 && b.y - a.y > (b.x - a.x) * upright
    }

    /// Из чего линия состоит на ёлке (точки в ширинах сцены, до волны): обычно — сама линия,
    /// вертикальная мишура — три ровных куска поперёк ёлки на ярусах, которые прошёл палец (не наползают друг на друга)
    static func parts(_ path: [Int], kind: DecorKind, shape: TreeShape) -> [[LinePoint]] {
        let p = LinePath.unpack(path)
        guard kind == .tinsel, p.count >= 2, isUpright(p) else { return [p] }
        let ys = p.map(\.y), lo = ys.min() ?? 0, hi = ys.max() ?? 0, total = LinePath.length(p)
        let pic = shape.picture, k = TreeShape.sceneAspect
        var used: [Double] = [], out: [[LinePoint]] = []
        for i in 0..<tiers {
            var y = lo + (hi - lo) * (Double(i) + 0.5) / Double(tiers)
            let x = xAt(y, p)
            // на ближайший просвет яруса, но не на занятый соседним куском
            if let m = shape.branches, pic.h > 0 {
                let space = max(0.02, m.spacing * shape.height / k)
                let v = (y - pic.y) / pic.h, room = space * 0.75 / pic.h
                if let s = m.valley(u: (x - pic.x) / max(1e-9, pic.w), v: v, reach: room) {
                    let snapped = pic.y + s * pic.h
                    if used.allSatisfy({ abs($0 - snapped) > space * 0.6 }) { y = snapped }
                }
            }
            guard used.allSatisfy({ abs($0 - y) > 0.03 }) else { continue }
            used.append(y)
            // кусок по ширине ёлки на этой высоте: длина — треть линии, не короче 0,12 и не длиннее 0,3 ширины сцены
            let half = max(0.03, shape.half(at: (y * k - shape.top) / max(0.01, shape.height)) * 0.86)
            let len = min(half * 2, max(0.12, min(0.3, total / Double(tiers) * 1.1)))
            let c = min(shape.cx + half - len / 2, max(shape.cx - half + len / 2, x))
            // у ёлки-фото кусок не ложится на нарисованные шары и бант (TreeAvoid): остаются куски между ними
            let tier = (0...16).map { LinePoint(x: c - len / 2 + len * Double($0) / 16, y: y) }
            out += shape.zones.isEmpty ? [tier] : shape.outside(tier).filter { LinePath.length($0) > 0.03 }
        }
        return out.isEmpty ? [p] : out
    }

    /// x линии на высоте y (первое пересечение; мимо — ближайшая по высоте точка)
    private static func xAt(_ y: Double, _ p: [LinePoint]) -> Double {
        for (a, b) in zip(p, p.dropFirst()) where (a.y - y) * (b.y - y) <= 0 {
            let d = b.y - a.y
            return abs(d) < 1e-9 ? a.x : a.x + (b.x - a.x) * (y - a.y) / d
        }
        return p.min { abs($0.y - y) < abs($1.y - y) }?.x ?? 0
    }

    /// Плавная линия с волной по веткам (точки в ширинах сцены). Без карты — та же плавная линия
    static func wave(_ raw: [LinePoint], kind: DecorKind, shape: TreeShape) -> [LinePoint] {
        let smooth = LinePath.smooth(raw)
        let walk = LineWalk(smooth), len = walk.length
        guard len > step * 2 else { return smooth }
        let n = Int((len / step).rounded(.up)), pic = shape.picture, map = shape.branches, power = reach(kind)
        var pts: [LinePoint] = [], dy: [Double] = []
        pts.reserveCapacity(n + 1); dy.reserveCapacity(n + 1)
        for i in 0...n {
            let at = walk.at(len * Double(i) / Double(n)), p = at.p
            // поперёк волна только у лежащей линии: у вертикальной гирлянды сдвиг по высоте ничего не даёт
            let flat = pow(abs(cos(at.angle)), 1.5)
            var d = 0.0
            if let map, pic.w > 0, pic.h > 0 {
                d = map.pull(u: (p.x - pic.x) / pic.w, v: (p.y - pic.y) / pic.h) * pic.h * power
                d = most * tanh(d / most)
            }
            // провисание между кончиками: вниз, у кончиков — выше
            let s = (1 - cos(2 * .pi * p.x / sagStep)) / 2 * sag
            pts.append(p); dy.append((d + s) * flat)
        }
        // плавно вдоль линии (Гаусс); концы — по тем точкам, что есть
        let r = max(1, Int((blur * 2.5 / step).rounded())), sigma = blur / step
        let w = (0...r).map { exp(-Double($0 * $0) / (2 * sigma * sigma)) }
        var out = pts
        for i in pts.indices {
            var sum = 0.0, wt = 0.0
            for k in -r...r where i + k >= 0 && i + k < dy.count { let q = w[abs(k)]; sum += dy[i + k] * q; wt += q }
            out[i].y += sum / max(1e-9, wt)
        }
        return out
    }

    /// куски линии на ёлке — уже с волной; split: false — как провёл палец (линию ещё ведут)
    static func shapes(_ path: [Int], kind: DecorKind, shape: TreeShape, split: Bool = true) -> [[LinePoint]] {
        (split ? parts(path, kind: kind, shape: shape) : [LinePath.unpack(path)]).filter { $0.count >= 1 }.map { wave($0, kind: kind, shape: shape) }
    }

    static func walks(_ path: [Int], kind: DecorKind, shape: TreeShape, split: Bool = true) -> [LineWalk] {
        shapes(path, kind: kind, shape: shape, split: split).map(LineWalk.init)
    }

    /// куски — как пути для хранения и клеток (лишние точки убраны)
    static func paths(_ path: [Int], kind: DecorKind, shape: TreeShape) -> [[Int]] {
        shapes(path, kind: kind, shape: shape).map { LinePath.pack(LinePath.simplify($0, eps: 0.0012)) }
    }
}
