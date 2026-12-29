import Foundation

/// Столбики справа: игрушки (и верхушки) · гирлянды · мишура; кнопки слева: парные украшения своей ёлки (за ними одинарные) и сердце — столбик, общий для обеих ёлок
enum DecorKind: String, Codable, CaseIterable, Hashable, Sendable {
    case toy, garland, tinsel, pair, heart

    static let main: [DecorKind] = [.toy, .garland, .tinsel]
    /// свайп вверх и вниз листает все столбики по кругу
    static let circle: [DecorKind] = [.toy, .garland, .tinsel, .pair, .heart]

    func swiped(_ step: Int) -> DecorKind { Self.circle[LoopMath.wrap((Self.circle.firstIndex(of: self) ?? 0) + step, Self.circle.count)] }

    /// вешается целиком (не ведётся пальцем)
    var hangs: Bool { self != .garland && self != .tinsel }

    /// следующий столбик по кругу: тройная кнопка. От пар и сердец — обратно к игрушкам
    func turned(_ step: Int) -> DecorKind {
        guard let i = Self.main.firstIndex(of: self) else { return .toy }
        return Self.main[LoopMath.wrap(i + step, Self.main.count)]
    }

    /// чья картинка у висящего украшения
    static func of(art: String) -> DecorKind { art.hasPrefix("toy_") ? .toy : (art.hasPrefix("lx_") ? .heart : .pair) }
}

/// Игрушка на ёлке. Место и ширина — в долях сцены, поэтому картина одинакова на любом iPhone и в готовом снимке
struct DecorItem: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    /// номер картинки в каталоге (toy_01)
    var art: String
    /// верхушка: на ёлке одна
    var top = false
    var x: Double
    var y: Double
    var width: Double
    /// поворот в радианах
    var angle: Double = 0

    static let minWidth = 0.05
    static let maxWidth = 0.6

    /// центр не выходит за край сцены, размер — в разумных пределах
    func clamped() -> DecorItem {
        var i = self
        i.x = min(0.98, max(0.02, x.isFinite ? x : 0.5))
        i.y = min(0.98, max(0.02, y.isFinite ? y : 0.5))
        i.width = min(Self.maxWidth, max(Self.minWidth, width.isFinite ? width : 0.15))
        i.angle = angle.isFinite ? angle : 0
        return i
    }
}

/// Гирлянда или мишура, проведённая пальцем. Линия хранится точками, а вид собирается из готового кусочка
struct Strand: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    var kind: DecorKind
    var art: String
    /// x, y, x, y … (LinePath.unit на сцену)
    var path: [Int]
}

/// Линия рисовалки
struct Scribble: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    var brush: Brush
    var color: Int
    var path: [Int]
    /// кусок после ластика: длина исходной линии до первой точки и зазор до неё (наклейки остаются на местах)
    var offset = 0.0
    var lead = 0.0
    /// размер наклеек и сердечек этой линии (DecorScale); nil — старая линия, размер 1
    var size: Double?
}

/// Кисти Тихой камеры: радуга, неоновые сердечки, неон и наклейки
enum Brush: String, Codable, CaseIterable, Hashable, Sendable {
    case rainbow, neon, heart
    case stHeartHolo = "st_heart_holo", stHeartRed = "st_heart_red", stHeartPink = "st_heart_pink"
    case stSakura = "st_sakura", stStrawberry = "st_strawberry", stCherry = "st_cherry", stButterfly = "st_butterfly", stSmile = "st_smile"

    /// открыта и без покупки
    var isFree: Bool { TrialClock.open(Self.allCases.firstIndex(of: self) ?? 0, start: 0, count: Self.allCases.count) }
    var isStamp: Bool { rawValue.hasPrefix("st_") }
    /// кисти, которым нужен цвет палитры (радуга и наклейки — свои цвета)
    var usesColor: Bool { self == .neon || self == .heart }
    /// шаг меток вдоль линии (точки экрана шириной 393)
    var step: Double { self == .rainbow || self == .neon ? 0 : 30 }
}

/// Всё, что человек сделал с ёлкой. Маленькое значение: его копии — это и есть шаги «назад»
struct SceneState: Codable, Equatable, Sendable {
    /// какая ёлка (номер из каталога)
    var tree: String
    var items: [DecorItem] = []
    var strands: [Strand] = []
    var scribbles: [Scribble] = []

    init(tree: String) { self.tree = tree }

    /// на ёлке ничего нет
    var isBare: Bool { items.isEmpty && strands.isEmpty && scribbles.isEmpty }

    /// та же ёлка без украшений
    var bare: SceneState { SceneState(tree: tree) }

    static let maxItems = 300
    static let maxStrands = 40
    var isFull: Bool { items.count >= Self.maxItems }

    /// рисовалка: линий и точек во всех линиях вместе. Старый черновик сверх предела открывается целиком, новое просто не добавляется
    static let maxScribbles = 300
    static let maxInkPoints = 12_000
    var inkPoints: Int { scribbles.reduce(0) { $0 + $1.path.count / 2 } }
    /// есть место ещё для одной линии; live — сколько точек сейчас под пальцем
    func hasInkRoom(live: Int = 0) -> Bool { scribbles.count < Self.maxScribbles && inkPoints + live < Self.maxInkPoints }

    mutating func update(_ id: UUID, _ change: (inout DecorItem) -> Void) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        change(&items[i])
        items[i] = items[i].clamped()
    }

    /// гирлянда или мишура целиком на новое место (сдвиг в ширинах сцены)
    mutating func shift(_ id: UUID, from path: [Int], dx: Double, dy: Double) {
        guard let i = strands.firstIndex(where: { $0.id == id }) else { return }
        let p = LinePath.unpack(path)
        guard let a = p.map(\.x).min(), let b = p.map(\.x).max(), let c = p.map(\.y).min(), let d = p.map(\.y).max() else { return }
        // хоть половина линии остаётся на экране
        let x = min(0.9 - (a + b) / 2, max(0.02 - (a + b) / 2, dx)), y = min(1.6 - (c + d) / 2, max(0.05 - (c + d) / 2, dy))
        // вся линия — на одно и то же целое число: форма не дрожит
        let ix = Int((x * LinePath.unit).rounded()), iy = Int((y * LinePath.unit).rounded())
        strands[i].path = path.indices.map { path[$0] + ($0 % 2 == 0 ? ix : iy) }
    }

    mutating func remove(_ id: UUID) {
        items.removeAll { $0.id == id }
        strands.removeAll { $0.id == id }
    }

    /// тронутый предмет — поверх остальных
    mutating func raise(_ id: UUID) {
        guard let i = items.firstIndex(where: { $0.id == id }), i != items.count - 1 else { return }
        items.append(items.remove(at: i))
    }

    /// верхушка одна: новая заменяет прежнюю
    mutating func setTopper(_ item: DecorItem) {
        items.removeAll(where: \.top)
        items.append(item.clamped())
    }
}
