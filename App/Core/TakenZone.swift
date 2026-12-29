import Foundation

/// Занятые места в обоих режимах — одна сетка 48×80 на сцену 3:5, та же, что у сервера «С друзьями» (FriendsCells).
/// По ней телефон не даёт повесить на занятое, из неё же серое размытие на ёлке (FriendsSpotsView).
/// р7 (п.19): серое — ровно сами занятые клетки (ширина игрушки или полосы), а не «куда середину новой не поставить»:
/// у той серое росло на ширину вещи в руке — полоса 4 мм выглядела вдвое шире. Сетка в долях сцены, поэтому на всех телефонах одинаково.
/// Рядом с занятым палец мягко притягивается к ближайшему свободному месту (nearest, nudge)
enum Taken {
    /// сила серого: р8 (владелец 23.12) — снова светлое, как в сборке 50 (0,55), ёлка под ним видна; показывается, только пока палец держит вещь над ёлкой
    static let strength = 0.55
    /// р7 (п.20): насколько далеко палец притягивается к свободному месту — доля ширины вещи (игрушки) или толщины (линии)
    static let pull = 0.6, linePull = 1.2

    /// клетки висящих игрушек; верхушка не в счёт (у неё своё место на макушке), except — та, что сейчас под пальцем
    static func toys(_ items: [DecorItem], except: UUID? = nil) -> FriendsMask {
        var m = FriendsMask()
        for i in items where !i.top && i.id != except { m.insert(FriendsCells.toy(x: i.x, y: i.y, width: i.width)) }
        return m
    }

    /// клетки гирлянд и мишуры: полоса толщиной в их рисунок (как у сервера). shape — ёлка: р8, линия занимает место там, где лежит (волной, вертикальная мишура — ярусами)
    static func lines(_ strands: [Strand], band: (Strand) -> (thick: Double, drop: Double)?, shape: TreeShape? = nil, except: UUID? = nil) -> FriendsMask {
        var m = FriendsMask()
        for s in strands where s.id != except {
            guard let b = band(s) else { continue }
            m.insert(cells(s.path, kind: s.kind, band: b, shape: shape))
        }
        return m
    }

    /// р8: клетки линии — по тому, как она лежит на ёлке shape (StrandForm); без ёлки — по точкам пальца
    static func cells(_ path: [Int], kind: DecorKind, band: (thick: Double, drop: Double), shape: TreeShape?) -> [Int] {
        guard let shape else { return FriendsCells.line(path, thick: band.thick, drop: band.drop) }
        var out: [Int] = [], seen = Set<Int>()
        for p in StrandForm.paths(path, kind: kind, shape: shape) {
            for c in FriendsCells.line(p, thick: band.thick, drop: band.drop) where seen.insert(c).inserted { out.append(c) }
        }
        return out
    }

    /// игрушку шириной width (доля сцены) с серединой в x, y (доли ширины и высоты сцены) повесить можно.
    /// hard — р10 (владелец 24.12 19:30): серое чужое место (чужие игрушки, гирлянды и мишура) — туда ни одной клетки
    static func fits(x: Double, y: Double, width: Double, in m: FriendsMask, hard: FriendsMask = FriendsMask()) -> Bool {
        FriendsCells.fits(FriendsCells.toy(x: x, y: y, width: width), hangs: true, in: m, hard: hard)
    }

    /// линию (точки в ширинах сцены, как LinePath) толщиной band повесить можно; hard — чужое, туда ни одной клетки
    static func fits(path: [Int], band: (thick: Double, drop: Double), in m: FriendsMask, hard: FriendsMask = FriendsMask(), kind: DecorKind = .garland, shape: TreeShape? = nil) -> Bool {
        FriendsCells.fits(cells(path, kind: kind, band: band, shape: shape), hangs: false, in: m, hard: hard)
    }

    /// р7 (п.20): ближайшее место около x, y (доли ширины и высоты сцены), где игрушка шириной width помещается и accept согласен:
    /// кольцами по полклетки, не дальше reach (ширин сцены). Само место подходит — оно и есть. nil — рядом свободного нет
    static func nearest(x: Double, y: Double, width: Double, in m: FriendsMask, hard: FriendsMask = FriendsMask(), reach: Double,
                        accept: (Double, Double) -> Bool = { _, _ in true }) -> (x: Double, y: Double)? {
        guard x.isFinite, y.isFinite, width.isFinite, width > 0, reach.isFinite else { return nil }
        if accept(x, y), fits(x: x, y: y, width: width, in: m, hard: hard) { return (x, y) }
        let step = 0.5 / Double(FriendsRules.gridW), rings = min(40, Int((reach / step).rounded(.down))), k = TreeShape.sceneAspect
        guard rings >= 1 else { return nil }
        for ring in 1...rings {
            let r = Double(ring) * step, n = max(8, Int((2 * .pi * r / step).rounded(.up)))
            // на кольце — где меньше всего задето; при равенстве — ближе к прямому «вниз» (игрушка висит, а не взлетает)
            var best: (x: Double, y: Double, hit: Int, a: Double)?
            for i in 0..<n {
                let a = Double(i) / Double(n) * 2 * .pi, px = x + r * sin(a), py = y + r * cos(a) * k
                guard px > 0, px < 1, py > 0, py < 1, accept(px, py) else { continue }
                let cells = FriendsCells.toy(x: px, y: py, width: width)
                guard FriendsCells.fits(cells, hangs: true, in: m, hard: hard) else { continue }
                let hit = m.hits(cells), turn = min(a, 2 * .pi - a)
                if best == nil || hit < best!.hit || hit == best!.hit && turn < best!.a { best = (px, py, hit, turn) }
            }
            if let b = best { return (b.x, b.y) }
        }
        return nil
    }

    /// р7 (п.20): линию (точки в ширинах сцены) чуть сдвинуть к ближайшему свободному месту: не дальше reach (ширин сцены). Сама подходит — она и есть
    static func nudge(path: [Int], band: (thick: Double, drop: Double), in m: FriendsMask, hard: FriendsMask = FriendsMask(), reach: Double, kind: DecorKind = .garland, shape: TreeShape? = nil,
                      accept: ([Int]) -> Bool = { _ in true }) -> [Int]? {
        guard path.count >= 2, path.count % 2 == 0, reach.isFinite else { return nil }
        if accept(path), fits(path: path, band: band, in: m, hard: hard, kind: kind, shape: shape) { return path }
        let step = 0.5 / Double(FriendsRules.gridW), rings = min(16, Int((reach / step).rounded(.down)))
        guard rings >= 1 else { return nil }
        for ring in 1...rings {
            let r = Double(ring) * step
            // по кольцу 12 сторон: сначала вниз и вверх (поперёк линии чаще всего и нужно), потом вбок
            for a in [0.0, 6, 1, 11, 5, 7, 2, 10, 4, 8, 3, 9].map({ $0 / 12 * 2 * .pi }) {
                let dx = Int((r * sin(a) * LinePath.unit).rounded()), dy = Int((r * cos(a) * LinePath.unit).rounded())
                let moved = path.enumerated().map { $0.offset % 2 == 0 ? $0.element + dx : $0.element + dy }
                if accept(moved), fits(path: moved, band: band, in: m, hard: hard, kind: kind, shape: shape) { return moved }
            }
        }
        return nil
    }

    /// р10 (владелец 24.12 19:30): линия дошла до серого чужого места — она там и кончается: самое длинное начало пути (не короче least ширин сцены),
    /// которое помещается. nil — даже начало не ложится. Сама подходит — она и есть
    static func cut(path: [Int], band: (thick: Double, drop: Double), in m: FriendsMask, hard: FriendsMask, least: Double, kind: DecorKind = .garland, shape: TreeShape? = nil) -> [Int]? {
        guard path.count >= 4, path.count % 2 == 0 else { return nil }
        let ok = { (n: Int) in fits(path: Array(path.prefix(n * 2)), band: band, in: m, hard: hard, kind: kind, shape: shape) }
        let all = path.count / 2
        if ok(all) { return path }
        // самое короткое допустимое начало
        var lo = 2
        while lo < all, LinePath.length(LinePath.unpack(Array(path.prefix(lo * 2)))) < least { lo += 1 }
        guard lo < all, ok(lo) else { return nil }
        // дальше — самое длинное, что ещё ложится (двоичный поиск: дальше от начала задевает больше)
        var hi = all - 1
        while lo < hi {
            let mid = (lo + hi + 1) / 2
            if ok(mid) { lo = mid } else { hi = mid - 1 }
        }
        return Array(path.prefix(lo * 2))
    }

    /// куда новую вещь не повесить: клетки, в которых её середина не пройдёт проверку FriendsCells.fits.
    /// Игрушка — шириной size; линия — полосой толщиной size (круг её толщины в каждой точке, правило «трети»).
    /// Под одиночной игрушкой выходит круг, у стоящих рядом — сплошная полоса одной ширины
    static func zone(_ m: FriendsMask, size: Double, hangs: Bool) -> FriendsMask {
        guard !m.isEmpty, size.isFinite, size > 0 else { return FriendsMask() }
        let w = FriendsRules.gridW, h = FriendsRules.gridH
        // ширина «игрушки», у которой круг клеток — как круг толщины линии (FriendsCells.toy: радиус 0.31 ширины)
        let probe = hangs ? size : size / 0.62
        // дальше этого от занятой клетки середина новой вещи ни на что не наступит
        let reach = Int((0.31 * probe * Double(w)).rounded(.up)) + 1
        var near = [Bool](repeating: false, count: w * h)
        for c in 0..<(w * h) where m[c] {
            let r = c / w, col = c % w
            for rr in max(0, r - reach)...min(h - 1, r + reach) { for cc in max(0, col - reach)...min(w - 1, col + reach) { near[rr * w + cc] = true } }
        }
        var out = FriendsMask()
        for c in 0..<(w * h) where near[c] {
            let x = (Double(c % w) + 0.5) / Double(w), y = (Double(c / w) + 0.5) / Double(h)
            let cells = FriendsCells.toy(x: x, y: y, width: probe)
            if !cells.isEmpty, !FriendsCells.fits(cells, hangs: hangs, in: m) { out.insert([c]) }
        }
        return out
    }
}

/// Что рисует слой занятых мест: маска и для какой вещи (size и hangs — что в руке; серое от них не зависит)
struct TakenInput: Equatable, Sendable {
    var mask = FriendsMask()
    var size = 0.0
    var hangs = true
    var strength = 0.5
    /// р8 (владелец 24.12): «С друзьями» — серое чуть темнее (FriendsSpots.tone)
    var dark = false

    /// клетки серого — р7 (п.19): ровно сами занятые клетки, шириной в игрушку или полосу, на всех телефонах одинаково
    var cells: FriendsMask { mask }
}
