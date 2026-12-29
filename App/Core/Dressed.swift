import Foundation

/// Готовые наряды ёлок: стартовый экран и автотест со снимками
enum Dressed {
    /// дуга поперёк ёлки: концы на ветках, середина провисает. u — место по высоте хвои: 0 — макушка, 1 — нижние ветки
    private static func swag(_ s: TreeShape, _ u: Double, drop: Double, from a: Double = 0, to b: Double = 1) -> [Int] {
        let top = s.edges.first?.t ?? 0, span = (s.edges.last?.t ?? 0.8) - top
        let sag = s.half(at: top + span * u) * 0.2
        return LinePath.pack((0...12).map { i in
            let t = a + (b - a) * Double(i) / 12, level = top + span * (u + drop * (t - 0.5))
            let x = s.cx + (t * 2 - 1) * s.half(at: level) * 0.86
            return LinePoint(x: x, y: s.sceneY(level) / TreeShape.sceneAspect + sag * sin(t * .pi))
        })
    }

    /// у ёлки-фото дуга не идёт по нарисованным шарам и банту: остаются куски между ними
    private static func lines(_ s: TreeShape, _ path: [Int]) -> [[Int]] {
        guard !s.zones.isEmpty else { return [path] }
        return s.outside(LinePath.unpack(path)).filter { LinePath.length($0) > 0.03 }.map(LinePath.pack)
    }

    /// для страницы App Store: каждая гирлянда, каждая мишура и по одной игрушке. В ряду половина — гирлянда, половина — мишура, в следующем наоборот
    static func full(_ t: Catalog.Tree, _ c: Catalog) -> SceneState {
        var s = SceneState(tree: t.id)
        guard let pack = c.sets[t.set] else { return s }
        let shape = t.shape, rows = max(pack.garlands.count, pack.tinsel.count)
        for r in 0..<rows {
            let u = 0.16 + 0.80 * Double(r) / Double(max(1, rows - 1)), left = r % 2 == 0
            if r < pack.tinsel.count { for p in lines(shape, swag(shape, u, drop: 0.05, from: left ? 0.52 : 0.02, to: left ? 0.98 : 0.48)) { s.strands.append(Strand(kind: .tinsel, art: pack.tinsel[r].id, path: p)) } }
            if r < pack.garlands.count { for p in lines(shape, swag(shape, u, drop: 0.05, from: left ? 0 : 0.5, to: left ? 0.5 : 1)) { s.strands.append(Strand(kind: .garland, art: pack.garlands[r].id, path: p)) } }
        }
        let toys = pack.toys.filter { !$0.isTop }, hearts = c.common.filter { $0.parts == nil }.prefix(7), singles = pack.pairs.filter { $0.parts == nil && !$0.isTop }.prefix(10)
        for e in toys + hearts + singles {
            let w = (e.width ?? 0.15) * 0.62, p = shape.freeSpot(avoiding: s.items, toyWidth: w)
            s.items.append(DecorItem(art: e.id, x: p.x, y: p.y, width: w))
        }
        top(&s, pack.toys.last { $0.isTop }, shape)
        return s
    }

    private static func top(_ s: inout SceneState, _ e: Catalog.Entry?, _ shape: TreeShape) {
        guard let e else { return }
        let w = (e.width ?? 0.17) * DecorScale.big
        s.setTopper(DecorItem(art: e.id, top: true, x: shape.tip.x, y: shape.tip.y - w * TreeShape.sceneAspect * ((e.sit ?? 0.97) - 0.5) + TreeShape.topperSeat, width: w))
    }

    /// сколько мелких игрушек на наряженной ёлке
    static let toys = 45

    /// room: ёлка-фото крупно — где игрушке можно висеть (x, y, ширина в долях сцены): не под лентой справа и не за краем экрана
    static func dressed(_ t: Catalog.Tree, _ c: Catalog, room: ((Double, Double, Double) -> Bool)? = nil) -> SceneState {
        var s = SceneState(tree: t.id)
        guard let pack = c.sets[t.set] else { return s }
        let shape = t.shape
        // у каждой ёлки свой наряд: мишура, гирлянды (сверху вниз), игрушки (номера, по кругу), верхушка
        let looks: [String: ([Int], [Int], [Int], Int)] = [
            "retro": ([1, 6, 5], [0, 3, 6, 7], Array(1...14), 19),
            "white": ([1, 8, 5], [4, 7, 1, 2], [3, 11, 10, 13, 4, 6, 14, 3, 9, 10, 11, 6, 13], 19),
            "candy": ([6, 5, 4], [3, 2, 8, 4], [6, 7, 8, 2, 4, 9, 10, 6, 7, 13, 2, 16, 4], 19),
            // розовая заснеженная: розовые капли, жемчуг, хрусталь, снежинки — к её хрустальным шарам
            "pinksnow": ([1, 5], [4, 2, 7], [7, 6, 4, 10, 11, 7, 6, 9, 2, 4, 10, 7, 6], 19)]
        let look = looks[t.id] ?? ([0, 3, 4], [5, 0, 8, 4], Array(1...14), 20)
        // гирлянды и мишура через одну, все чуть наклонены в одну сторону — будто обвивают ёлку
        for (n, i) in look.0.enumerated() where i < pack.tinsel.count {
            for p in lines(shape, swag(shape, 0.31 + 0.24 * Double(n), drop: 0.06)) { s.strands.append(Strand(kind: .tinsel, art: pack.tinsel[i].id, path: p)) }
        }
        for (n, i) in look.1.enumerated() where i < pack.garlands.count {
            for p in lines(shape, swag(shape, 0.19 + 0.24 * Double(n), drop: 0.06)) { s.strands.append(Strand(kind: .garland, art: pack.garlands[i].id, path: p)) }
        }
        // мелкие игрушки (ползунок слева): каждая — на самое свободное место
        let list = look.2.compactMap { n in pack.toys.first { $0.id == String(format: "toy_%02d", n) } }
        for n in 0..<(list.isEmpty ? 0 : toys) {
            let e = list[n % list.count], w = (e.width ?? 0.15) * DecorScale.small
            let p = shape.freeSpot(avoiding: s.items, toyWidth: w, allowed: room.map { f in { f($0, $1, w) } })
            s.items.append(DecorItem(art: e.id, x: p.x, y: p.y, width: w))
        }
        top(&s, pack.toys.first { $0.id == "toy_\(look.3)" }, shape)
        return s
    }
}
