import Foundation

/// Список ёлок и украшений (Res/catalog.json, собирает tools/cut_sheets.py). Новая ёлка или игрушка = картинка и строка, код не меняется
struct Catalog: Codable, Sendable {
    struct Bulb: Codable, Equatable, Sendable {
        /// размер картинки и точка, которой лампочка висит на проводе (доли картинки)
        var w: Double, h: Double, ax: Double, ay: Double
        /// цвет свечения
        var c: String
    }
    /// из чего собирается гирлянда: провод и три лампочки по очереди (всё — в точках листа)
    struct Light: Codable, Equatable, Sendable {
        var step: Double
        var wire: [Double]
        var wireY: Double
        var bulbs: [Bulb]
    }
    struct Entry: Codable, Equatable, Identifiable, Sendable {
        var id: String
        /// игрушки: ширина по умолчанию в долях ширины сцены
        var width: Double?
        /// верхушки: какая точка картинки по высоте садится на макушку (1 — самый низ)
        var sit: Double?
        var light: Light?
        /// мишура: ширина и высота кусочка
        var tile: [Double]?
        /// пара: две картинки, вешаются по одной
        var parts: [String]?
        var isTop: Bool { sit != nil }
        /// что вешается: у пары — обе половинки, у остальных — сама картинка
        var pieces: [String] { parts ?? [id] }
    }
    struct Pack: Codable, Sendable {
        var toys: [Entry]
        var garlands: [Entry]
        var tinsel: [Entry]
        var pairs: [Entry]
    }
    struct Tree: Codable, Sendable, Identifiable {
        var id: String
        /// чей набор украшений
        var set: String
        /// цвет воздуха вокруг: верх и низ
        var sky: [String]
        var shape: TreeShape
        /// особенная ёлка: открывается разовой покупкой
        var extra: Bool?
        /// с какой карточки начинаются её столбики (вид → украшение); нет — с первой
        var start: [String: String]?
    }

    var version: Int
    var trees: [Tree]
    var sets: [String: Pack]
    /// столбик кнопки-сердца: один на все ёлки
    var common: [Entry]

    /// ёлку можно украшать «С друзьями»: ёлка-фото — только одному (на сервере её нет)
    static func together(_ t: Tree) -> Bool { t.shape.photo == nil }

    func tree(_ id: String) -> Tree { trees.first { $0.id == id } ?? trees.first ?? Tree(id: id, set: id, sky: ["1E1B22", "1E1B22"], shape: .fallback) }
    func shape(_ id: String) -> TreeShape { tree(id).shape }

    /// соседняя ёлка по кругу
    func neighbour(_ id: String, _ step: Int) -> String {
        guard let i = trees.firstIndex(where: { $0.id == id }) else { return trees.first?.id ?? id }
        return trees[LoopMath.wrap(i + step, trees.count)].id
    }

    func entries(_ kind: DecorKind, tree id: String) -> [Entry] {
        if kind == .heart { return common }
        guard let s = sets[tree(id).set] else { return [] }
        switch kind {
        case .toy: return s.toys
        case .garland: return s.garlands
        case .tinsel: return s.tinsel
        case .pair: return s.pairs
        case .heart: return common
        }
    }

    /// controls (23.12): украшения вида из любого набора: из набора ёлки — как есть, из чужого — с пометкой набора («toy_12@retro»)
    func entries(_ kind: DecorKind, tree id: String, set s: String?) -> [Entry] {
        guard kind != .heart, let s, s != tree(id).set else { return entries(kind, tree: id) }
        guard let p = sets[s] else { return [] }
        let list: [Entry]
        switch kind {
        case .toy: list = p.toys
        case .garland: list = p.garlands
        case .tinsel: list = p.tinsel
        case .pair: list = p.pairs
        case .heart: list = common
        }
        return list.map { e in
            var e = e
            e.id = ArtPath.marked(e.id, s)
            e.parts = e.parts?.map { ArtPath.marked($0, s) }
            return e
        }
    }

    /// карточка, с которой начинается столбик этой ёлки
    func first(_ kind: DecorKind, tree id: String) -> Entry? {
        let list = entries(kind, tree: id), s = tree(id).start?[kind.rawValue]
        return list.first { $0.id == s } ?? list.first
    }

    /// без покупки после бесплатных дней: первые три украшения каждого вида, считая с начала столбика этой ёлки. Верхушки — отдельный вид
    func isFree(_ kind: DecorKind, _ e: Entry, tree id: String) -> Bool {
        let list = entries(kind, tree: id).filter { $0.isTop == e.isTop }
        guard let i = list.firstIndex(where: { $0.id == e.id }) else { return false }
        return TrialClock.open(i, start: e.isTop ? 0 : list.firstIndex { $0.id == first(kind, tree: id)?.id } ?? 0, count: list.count)
    }

    /// украшение с пометкой чужого набора («toy_12@retro») ищется в том наборе (DecorGroup, 23.12)
    func entry(_ kind: DecorKind, _ art: String, tree id: String) -> Entry? { entries(kind, tree: id, set: ArtPath.foreign(art)).first { $0.id == art } }

    /// висящее украшение: игрушка, одинарное или половинка пары
    func hanging(_ art: String, tree id: String) -> Entry? { entries(.of(art: art), tree: id, set: ArtPath.foreign(art)).first { $0.pieces.contains(art) } }

    /// старое сохранение: предметы, которых в каталоге больше нет, убираем
    func cleaned(_ s: SceneState) -> SceneState {
        var s = s
        s.items = s.items.filter { hanging($0.art, tree: s.tree) != nil }.map { $0.clamped() }
        s.strands = s.strands.filter { $0.path.count >= 4 && entry($0.kind, $0.art, tree: s.tree) != nil }
        return s
    }

    static func load(_ url: URL?) -> Catalog {
        guard let url, let d = try? Data(contentsOf: url), var c = try? JSONDecoder().decode(Catalog.self, from: d) else { return .empty }
        // р8: карта веток каждой ёлки лежит рядом с её картинкой (tools/branch_map.py)
        let dir = url.deletingLastPathComponent().appendingPathComponent("trees")
        for i in c.trees.indices { c.trees[i].shape.branches = BranchMap.load(dir.appendingPathComponent(c.trees[i].id + "_branches.json")) }
        return c
    }

    static let empty = Catalog(version: 0, trees: [], sets: [:], common: [])
}

extension TreeShape {
    static let fallback = TreeShape(aspect: 2.0 / 3, height: 0.74, bottom: 0.97, cx: 0.425, edges: [
        .init(t: 0.01, half: 0.01), .init(t: 0.2, half: 0.12), .init(t: 0.45, half: 0.26), .init(t: 0.8, half: 0.43)])
}
