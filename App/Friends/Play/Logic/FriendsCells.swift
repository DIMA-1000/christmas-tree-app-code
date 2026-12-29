import Foundation

/// Занятые места: сетка 48×80 на сцену 3:5, клетка квадратная (1/48 ширины сцены). Бит на клетку, младший бит первым — как у сервера
struct FriendsMask: Equatable, Sendable {
    static let count = FriendsRules.gridW * FriendsRules.gridH
    private(set) var bytes = [UInt8](repeating: 0, count: (FriendsMask.count + 7) / 8)

    init() {}

    /// маска с сервера; битая строка — пустая сетка
    init(base64: String) {
        guard let d = Data(base64Encoded: base64) else { return }
        for (i, b) in d.prefix(bytes.count).enumerated() { bytes[i] = b }
    }

    init<S: Sequence>(_ cells: S) where S.Element == Int { insert(cells) }

    subscript(_ c: Int) -> Bool { c >= 0 && c < Self.count && bytes[c >> 3] & UInt8(1 << (c & 7)) != 0 }

    var isEmpty: Bool { bytes.allSatisfy { $0 == 0 } }
    var base64: String { Data(bytes).base64EncodedString() }

    mutating func insert<S: Sequence>(_ cells: S) where S.Element == Int {
        for c in cells where c >= 0 && c < Self.count { bytes[c >> 3] |= UInt8(1 << (c & 7)) }
    }

    mutating func remove<S: Sequence>(_ cells: S) where S.Element == Int {
        for c in cells where c >= 0 && c < Self.count { bytes[c >> 3] &= ~UInt8(1 << (c & 7)) }
    }

    /// сколько из этих клеток уже занято
    func hits(_ cells: [Int]) -> Int { cells.reduce(0) { $0 + (self[$1] ? 1 : 0) } }
    /// обе маски вместе: занято в одной или в другой
    func union(_ o: FriendsMask) -> FriendsMask { var m = self; for i in m.bytes.indices where i < o.bytes.count { m.bytes[i] |= o.bytes[i] }; return m }
}

/// Какие клетки занимает украшение — по договору с сервером (FRIENDS.md)
enum FriendsCells {
    static let w = FriendsRules.gridW, h = FriendsRules.gridH

    /// игрушка: круг радиусом 0.62 половины её ширины. x — доля ширины сцены, y — доля высоты
    static func toy(x: Double, y: Double, width: Double) -> [Int] {
        let r = 0.31 * width * Double(w), cx = x * Double(w), cy = y * Double(h)
        guard r.isFinite, cx.isFinite, cy.isFinite, r < Double(w) else { return [] }
        var out: [Int] = []
        disc(cx, cy, r) { out.append($0) }
        // совсем маленькая — хотя бы клетка под серединой
        if out.isEmpty, cx >= 0, cy >= 0, Int(cx) < w, Int(cy) < h { out = [Int(cy) * w + Int(cx)] }
        return out
    }

    /// линия: полоса толщиной в её рисунок вдоль той же плавной кривой, что на экране. drop — середина полосы ниже линии (лампочки висят под проводом)
    static func line(_ path: [Int], thick: Double, drop: Double = 0) -> [Int] {
        let pts = LinePath.smooth(LinePath.unpack(path))
        guard let first = pts.first, thick > 0 else { return [] }
        // в клетках: x и y сцены — в её ширинах, клетка — 1/48 ширины
        let k = Double(w), r = max(0.5, thick * k / 2), d = drop * k
        var seen = Set<Int>()
        func mark(_ x: Double, _ y: Double) {
            disc(x, y + d, r) { seen.insert($0) }
        }
        var prev = first
        mark(first.x * k, first.y * k)
        for p in pts.dropFirst() {
            // шаг — полклетки, чтобы полоса шла без дыр
            let n = max(1, Int((prev.distance(p) * k / 0.5).rounded(.up)))
            for i in 1...n {
                let t = Double(i) / Double(n)
                mark((prev.x + (p.x - prev.x) * t) * k, (prev.y + (p.y - prev.y) * t) * k)
            }
            prev = p
        }
        return seen.sorted()
    }

    /// клетки, чья середина внутри круга (в клетках); за краем сетки — ничего
    private static func disc(_ x: Double, _ y: Double, _ r: Double, _ put: (Int) -> Void) {
        guard x.isFinite, y.isFinite, r.isFinite, x > -r, y > -r, x < Double(w) + r, y < Double(h) + r else { return }
        let r0 = max(0, Int((y - r).rounded(.down))), r1 = min(h - 1, Int((y + r).rounded(.up)))
        let c0 = max(0, Int((x - r).rounded(.down))), c1 = min(w - 1, Int((x + r).rounded(.up)))
        guard r0 <= r1, c0 <= c1 else { return }
        for row in r0...r1 {
            for col in c0...c1 {
                let dx = Double(col) + 0.5 - x, dy = Double(row) + 0.5 - y
                if dx * dx + dy * dy <= r * r { put(row * w + col) }
            }
        }
    }

    /// р7 (п.19, п.21): какая доля рисунка линии занимает место. Мишура: плотная часть картинки — около 0,86 её высоты (замер Res: прозрачность
    /// больше половины), и местами её прикрывают передние веточки (р8, StrandForm) — занято 0,8. Гирлянда: лампочки целиком, провод местами под хвоей — 0,9
    static let tinselBand = 0.8, garlandBand = 0.9

    /// толщина того, что занимает линия, и насколько середина полосы ниже самой линии (ширины сцены)
    static func band(_ e: Catalog.Entry) -> (thick: Double, drop: Double) {
        if let t = e.tile, t.count == 2 { return (t[1] * StrandSpec.tinselScale * tinselBand, 0) }
        guard let l = e.light, l.step > 0, let tall = l.bulbs.max(by: { $0.h < $1.h }) else { return (0.05, 0) }
        let unit = StrandSpec.bulbSize / l.step, ay = l.bulbs.map(\.ay).reduce(0, +) / Double(max(1, l.bulbs.count))
        return (tall.h * unit * garlandBand, (0.5 - ay) * tall.h * unit)
    }

    /// место свободно: игрушке можно задеть не больше четверти своих клеток, линии — трети
    static func fits(_ cells: [Int], hangs: Bool, in mask: FriendsMask) -> Bool {
        guard !cells.isEmpty else { return false }
        let hit = mask.hits(cells)
        return hangs ? hit * 4 <= cells.count : hit * 3 <= cells.count
    }

    /// р10 (владелец 24.12 19:30): то же, и чужое место hard (серое: чужие игрушки, гирлянды и мишура) не задето ни одной клеткой.
    /// По своему можно: своё — только в mask (игрушка на свою мишуру — можно). Сервер: tree.js hang (OTHER_OVERLAP = 0)
    static func fits(_ cells: [Int], hangs: Bool, in mask: FriendsMask, hard: FriendsMask) -> Bool {
        fits(cells, hangs: hangs, in: mask) && hard.hits(cells) == 0
    }
}
