import Foundation

struct UnitPoint2: Codable, Equatable, Hashable, Sendable {
    var x: Double
    var y: Double
}

/// Форма ёлки: по ней игрушки встают на свободные ветки, а палец понимает, где ёлка.
/// Числа лежат в catalog.json; их измеряет tools/cut_sheets.py
struct TreeShape: Codable, Equatable, Sendable {
    /// точка контура: t — высота (0 — верх картинки, 1 — низ), half — половина ширины хвои в долях ширины картинки
    struct Edge: Codable, Equatable, Sendable { var t: Double; var half: Double }
    /// рамка ёлки на фото (доли фото) и сколько продлевается фото вокруг: bleedX — доли ширины фото с каждого бока, bleedY — доли высоты сверху и снизу
    struct Photo: Codable, Equatable, Sendable { var x: Double; var y: Double; var w: Double; var h: Double; var bleedX: Double; var bleedY: Double }

    /// ширина картинки ёлки, деленная на высоту
    var aspect: Double
    /// высота ёлки в долях высоты сцены и линия низа подставки
    var height: Double
    var bottom: Double
    /// ось ёлки: на экране она чуть левее середины — справа лента; в снимке ёлка стоит ровно посередине
    var cx = 0.5
    var edges: [Edge]
    /// половина ширины подставки в долях ширины картинки: по ней ложится тень на полу
    var stand: Double?
    /// на сколько макушка сбоку от оси (доли ширины картинки): там стоит украшение-верхушка
    var lean: Double?
    /// самые дальние кончики веток справа, от макушки до высоты i/80 (доли ширины картинки): чтобы ёлка не зашла под ленту
    var reach: [Double]?
    /// ёлка-фото вместе с фоном: где на фото сама ёлка (её рамку описывают остальные поля) и запас мягкого продления краёв
    var photo: Photo?
    /// нарисованные на ёлке шары и бант: туда не вешают и гирлянды не ведут (TreeAvoid.swift). Нет — везде можно
    var avoid: [[Double]]?
    /// р8: карта веток (Res/trees/<id>_branches.json, читает Catalog.load): по ней мишура и гирлянды ложатся волнами между ярусами
    var branches: BranchMap?
    /// самое широкое место вместе с кончиками веток (доли ширины картинки)
    var far: Double { max(reach?.last ?? 0, edges.map(\.half).max() ?? 0.5) }

    /// на сколько трубка верхушки надета на макушку (доли высоты сцены): верхушка закрывает кончик
    static let topperSeat = 0.05

    /// сцена 3:5 (ширина / высота)
    static let sceneAspect = 0.6

    /// ширина ёлки в долях ширины сцены
    var width: Double { height * aspect / Self.sceneAspect }
    var top: Double { bottom - height }

    /// половина ширины хвои на высоте t (в долях ширины сцены)
    func half(at t: Double) -> Double {
        guard let first = edges.first, let last = edges.last else { return 0 }
        if t <= first.t { return first.half * width }
        if t >= last.t { return last.half * width }
        for (a, b) in zip(edges, edges.dropFirst()) where t <= b.t {
            let k = (t - a.t) / max(0.0001, b.t - a.t)
            return (a.half + (b.half - a.half) * k) * width
        }
        return last.half * width
    }

    func sceneY(_ t: Double) -> Double { top + t * height }

    /// точка на ёлке (с запасом по краям): здесь палец ведёт гирлянду, рядом — листает
    func contains(x: Double, y: Double, margin: Double = 0.05) -> Bool {
        let t = (y - top) / height
        guard let a = edges.first?.t, t > a - 0.03, t < 1.0 else { return false }
        return abs(x - cx) <= max(half(at: t), half(at: t - 0.08)) + margin
    }

    /// верхушка ёлки в сцене
    var tip: UnitPoint2 { UnitPoint2(x: cx + (lean ?? 0) * width, y: sceneY(edges.first?.t ?? 0)) }

    // MARK: свободное место для игрушки

    /// Места рядами внутри контура: шаг рядов и мест — по размеру игрушки, ряды идут от макушки до нижних веток.
    /// step — шаг сетки (по умолчанию сама игрушка); мельче — места в просветах
    func spots(toyWidth: Double = 0.14, step: Double? = nil) -> [UnitPoint2] {
        guard let first = edges.first, let last = edges.last, toyWidth > 0, height > 0 else { return [] }
        let gap = max(0.01, step ?? toyWidth)
        // доли высоты ёлки в одной ширине сцены
        let k = Self.sceneAspect / height
        // сверху — сразу под трубкой верхушки, снизу игрушка висит целиком на хвое
        let low = max(first.t, last.t - toyWidth * 0.45 * k)
        let high = min(low, first.t + Self.topperSeat / height + toyWidth * 0.5 * k)
        let rows = max(1, Int(((low - high) / (gap * 0.9 * k)).rounded()) + 1)
        var out: [UnitPoint2] = [], prev = 0
        for r in 0..<rows {
            let t = rows == 1 ? low : high + (low - high) * Double(r) / Double(rows - 1)
            let room = max(0, half(at: t) - toyWidth * 0.45)
            var n = Int((room * 2 / (gap * 0.95)).rounded(.down)) + 1
            // чёт и нечет чередуются: игрушки висят вразбежку, не столбиком
            if n > 1, n % 2 == prev % 2 { n -= 1 }
            prev = n
            for c in 0..<n {
                // один в ряду — чуть в сторону от оси
                let x = n == 1 ? (r % 2 == 0 ? -0.35 : 0.35) * room : -room + room * 2 * Double(c) / Double(n - 1)
                out.append(UnitPoint2(x: cx + x, y: sceneY(t)))
            }
        }
        // нарисованные шары и бант ёлки-фото: на них мест нет
        guard avoid?.isEmpty == false else { return out }
        let list = zones, pad = Self.toyPad * toyWidth
        return out.filter { !blocked(LinePoint(x: $0.x, y: $0.y / Self.sceneAspect), pad: pad, list) }
    }

    /// Самое свободное место: не на игрушке, и вокруг просторнее всего. Порядок постоянный — без случайности
    /// allowed: где игрушке можно висеть (ёлка-фото крупно: не под лентой справа и не за краем экрана); мест нет — как без него
    func freeSpot(avoiding items: [DecorItem], toyWidth: Double = 0.14, allowed: ((Double, Double) -> Bool)? = nil) -> UnitPoint2 {
        func keep(_ list: [UnitPoint2]) -> [UnitPoint2] {
            guard let allowed else { return list }
            let ok = list.filter { allowed($0.x, $0.y) }
            return ok.isEmpty ? list : ok
        }
        let all = keep(spots(toyWidth: toyWidth))
        guard !all.isEmpty else { return UnitPoint2(x: cx, y: 0.5) }
        // по высоте: каждому месту сравнивать только соседние ряды — с 300 игрушками мгновенно
        let toys = items.filter { !$0.top }.sorted { $0.y < $1.y }
        guard !toys.isEmpty else {
            // первая игрушка — на видном месте чуть выше середины
            let aim = UnitPoint2(x: cx - 0.08, y: sceneY(0.5))
            return all.min { dist($0, aim) < dist($1, aim) } ?? all[0]
        }
        let k = Self.sceneAspect, count = toys.count
        let xs = toys.map(\.x), ys = toys.map { $0.y / k }
        // чужая игрушка крупнее — она занимает больше места
        let extra = toys.map { ($0.width - toyWidth) / 2 }, most = max(0, extra.max() ?? 0)
        // сколько хвои приходится на одну игрушку: так далеко и смотрим вокруг
        let share = (half(at: 1) * height / k / Double(count)).squareRoot()
        var best = all[0], step = toyWidth
        for turn in 0..<4 {
            // места такого шага заняты — ищем в просветах, сеткой мельче
            if turn > 0 { step *= 0.6 }
            let reach = max(step * 2.2, share * 2.5), far = reach + most
            var least = Double.infinity, found = false, from = 0
            for p in turn == 0 ? all : keep(spots(toyWidth: toyWidth, step: step)) {
                let y = p.y / k
                while from < count, ys[from] < y - far { from += 1 }
                var crowd = 0.0, free = true, i = from
                while i < count, ys[i] <= y + far {
                    let dx = xs[i] - p.x, dy = ys[i] - y
                    if dx < far, dx > -far {
                        let d = (dx * dx + dy * dy).squareRoot() - extra[i]
                        if d < step * 0.6 { free = false; if turn < 3 { break } }
                        if d < reach { let q = 1 - max(0, d) / reach; crowd += q * q * q }
                    }
                    i += 1
                }
                if free || turn == 3, crowd < least - 1e-9 { least = crowd; best = p; found = true }
            }
            if found { break }
        }
        return best
    }

    /// расстояние в ширинах сцены (высота сцены больше ширины)
    private func dist(_ a: UnitPoint2, _ b: UnitPoint2) -> Double {
        let dx = a.x - b.x, dy = (a.y - b.y) / Self.sceneAspect
        return (dx * dx + dy * dy).squareRoot()
    }
}
