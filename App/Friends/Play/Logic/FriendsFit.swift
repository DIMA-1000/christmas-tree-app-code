import Foundation

/// Размеры украшений на общей ёлке. До 110 предметов на одной ёлке: игрушки — как средний ползунок, а на полной ёлке чуть мельче,
/// чтобы ёлка была нарядной, а не залепленной; линии — короче, чтобы всем хватило места. У всех участников числа одинаковые: считаются от total
struct FriendsFit: Sendable {
    let shape: TreeShape
    /// сколько украшений роздано на ёлку
    let total: Int

    /// размер игрушек по ползунку — его середина
    static let middle = DecorScale.factor(0.5)
    /// какую долю хвои закрывают картинки игрушек (без прозрачных краёв) и полосы линий
    static let toyCover = 0.48, lineCover = 0.65
    /// картинка игрушки закрывает около 45 % своего квадрата (замер по Res)
    static let fill = 0.45
    /// короче этого линия не бывает: 6 лампочек
    static let shortest = 0.33

    /// площадь хвои в квадратах ширины сцены
    static func area(_ s: TreeShape) -> Double {
        let k = s.height / TreeShape.sceneAspect
        return zip(s.edges, s.edges.dropFirst()).reduce(0) { $0 + ($1.1.t - $1.0.t) * ($1.0.half + $1.1.half) * s.width * k }
    }

    /// примерно столько линий на ёлке: 13 % гирлянд и 8 % мишуры (FRIENDS.md)
    var lines: Int { Int((Double(total) * 0.21).rounded()) }
    var toys: Int { max(0, total - lines - 1) }

    /// доля размера из каталога для игрушек: середина ползунка, на полной ёлке меньше, но не мельче левого края ползунка
    var scale: Double {
        let need = Double(toys) * Self.fill * 0.155 * 0.155
        guard need > 0 else { return Self.middle }
        return min(Self.middle, max(DecorScale.small, (Self.toyCover * Self.area(shape) / need).squareRoot()))
    }

    /// ширина на ёлке: верхушка всегда крупная
    func width(_ e: Catalog.Entry) -> Double { e.isTop ? (e.width ?? 0.17) * DecorScale.big : (e.width ?? 0.15) * scale }

    /// р8 (владелец 24.12): одна мишура или гирлянда за раз — вдвое длиннее, чем было (короткая выглядела «червяком»); кусок стоит столько же
    static let stroke = 2.0
    /// чисел в пути линии не больше, чем принимает сервер (MAX_PATH в server/friends/src/rules.js)
    static let mostPath = 200

    /// предел длины линии: обычный, а когда линий много — короче, чтобы все поместились (и всё равно вдвое длиннее прежнего, stroke)
    func limit(_ e: Catalog.Entry, kind: DecorKind) -> Double {
        let normal = StrandSpec.limit(kind), thick = FriendsCells.band(e).thick
        guard lines > 0, thick > 0 else { return normal }
        return min(normal, Self.stroke * max(min(Self.shortest, normal), Self.lineCover * Self.area(shape) / Double(lines) / thick))
    }

    /// верхушка на макушке — как в обычном режиме (EditorModel.tipItem)
    func crown(_ e: Catalog.Entry) -> (x: Double, y: Double, width: Double) {
        let w = width(e), tip = shape.tip
        return (tip.x, tip.y - w * TreeShape.sceneAspect * ((e.sit ?? 0.97) - 0.5) + TreeShape.topperSeat, w)
    }

    /// Допуск касания под нижними ветками в точках экрана (несколько миллиметров, одинаково на телефонах).
    static let bottomTouchPoints: CGFloat = 12

    /// Место касания (x — доля ширины сцены, y — высоты). Внешняя часть картинки украшения может
    /// заходить под кнопки; центр должен быть в открытом месте. Геометрия кнопок остаётся прежней.
    static func reachable(x: Double, y: Double, frame: CGRect, shut: [CGRect]) -> Bool {
        guard x.isFinite, y.isFinite, frame.width > 0, frame.height > 0 else { return false }
        let center = CGPoint(x: frame.minX + CGFloat(x) * frame.width, y: frame.minY + CGFloat(y) * frame.height)
        return !shut.contains { $0.contains(center) }
    }

    /// Куда сядет игрушка, отпущенная здесь; nil — мимо ёлки. Низ — по контуру конкретной ёлки,
    /// а не по общей доле высоты; касание чуть ниже веток подтягивается к их нижнему краю.
    /// bottomTolerance передаётся в долях высоты сцены; при поиске свободного места допуск не нужен.
    func spot(x: Double, y: Double, width: Double, bottomTolerance: Double = 0) -> UnitPoint2? {
        guard let first = shape.edges.first?.t, let last = shape.edges.last?.t,
              shape.height > 0, x.isFinite, y.isFinite, width.isFinite, width > 0,
              bottomTolerance.isFinite else { return nil }
        let r = width * 0.5 * TreeShape.sceneAspect
        let floor = shape.sceneY(first) + TreeShape.topperSeat + r * 0.7
        let low = shape.sceneY(last)
        guard floor <= low, y > shape.top - 0.04, y <= low + max(0, bottomTolerance) else { return nil }
        let y2 = min(low, max(y, floor)), t = (y2 - shape.top) / shape.height
        let half = max(shape.half(at: t), shape.half(at: t - 0.05)), dx = x - shape.cx
        guard abs(dx) <= half + 0.1 else { return nil }
        return UnitPoint2(x: shape.cx + min(half, max(-half, dx)), y: y2)
    }

    /// свободное место для игрушки: где меньше всего занято, ближе к середине ёлки. nil — места нет.
    /// allowed — где можно по раскладке экрана (р6: не под столбиками и плитками)
    /// step — шаг поиска (по умолчанию полширины игрушки; мельче — находит и просветы)
    /// hard — р10: серое чужое место, туда ни одной клетки (FriendsCells.fits)
    func freeToy(width: Double, in mask: FriendsMask, hard: FriendsMask = FriendsMask(), allowed: ((Double, Double) -> Bool)? = nil, step: Double? = nil) -> UnitPoint2? {
        var best: (p: UnitPoint2, score: Double)?
        let mid = UnitPoint2(x: shape.cx, y: shape.sceneY(0.55))
        let gap = step ?? width * 0.5
        let base = shape.spots(toyWidth: width, step: gap)
        func consider(_ p: UnitPoint2) {
            guard let q = spot(x: p.x, y: p.y, width: width), allowed?(q.x, q.y) ?? true else { return }
            let c = FriendsCells.toy(x: q.x, y: q.y, width: width)
            guard FriendsCells.fits(c, hangs: true, in: mask, hard: hard) else { return }
            let dx = q.x - mid.x, dy = (q.y - mid.y) / TreeShape.sceneAspect
            let score = Double(mask.hits(c)) / Double(c.count) * 4 + (dx * dx + dy * dy).squareRoot() * 0.5
            if best == nil || score < best!.score { best = (q, score) }
        }
        for p in base { consider(p) }
        // Прежний поиск неизменен; только если не нашёл места, проверяем новые края/нижний ряд,
        // чтобы «места нет» не сработало, пока там ещё можно повесить украшение.
        if best == nil { for p in edgeSpots(from: base, width: width, gap: gap) { consider(p) } }
        return best?.p
    }

    /// Дополнительные кандидаты: края обычных рядов и последний ряд на нижней хвое.
    private func edgeSpots(from base: [UnitPoint2], width: Double, gap: Double) -> [UnitPoint2] {
        guard let last = shape.edges.last?.t, gap > 0, gap.isFinite else { return [] }
        let low = shape.sceneY(last)
        var out: [UnitPoint2] = []
        for y in Set(base.map(\.y)).sorted() {
            let t = (y - shape.top) / shape.height
            let half = max(shape.half(at: t), shape.half(at: t - 0.05))
            out += [UnitPoint2(x: shape.cx - half, y: y), UnitPoint2(x: shape.cx + half, y: y)]
        }
        let half = max(shape.half(at: last), shape.half(at: last - 0.05))
        let count = max(1, Int((half * 2 / max(0.01, gap)).rounded(.up)))
        out += (0...count).map { i in UnitPoint2(x: shape.cx - half + half * 2 * Double(i) / Double(count), y: low) }
        guard shape.avoid?.isEmpty == false else { return out }
        let zones = shape.zones, pad = TreeShape.toyPad * width
        return out.filter { !shape.blocked(LinePoint(x: $0.x, y: $0.y / TreeShape.sceneAspect), pad: pad, zones) }
    }

    /// р7 (п.22): «места больше нет» — проверяем, когда повешено не меньше этой доли (как FULL_SHARE сервера).
    /// р10: чужое серое занято для всего — места меньше, тесная ёлка упирается раньше половины: 0,2 (конец — только когда места нет у всех)
    static let fullShare = 0.2

    /// р7 (п.22): ни одному из этих украшений на ёлке нет места: ни самой узкой игрушке (поиск мелким шагом, с просветами),
    /// ни самой тонкой линии самой короткой длины. Верхушка место находит всегда.
    /// reach — куда палец достаёт на этом телефоне (не под столбиками и плитками, FriendsPlay.reachable): свободное только под кнопками
    /// не держит игру до 30 минут. Каждый участник отвечает за свою руку, конец ёлки решает сервер — у всех одновременно
    /// hard — р10 (владелец 24.12 19:30): серое чужое место — для «места нет» оно занято для всего, как при касании (FriendsPlay.hard)
    func noRoom(_ list: [(entry: Catalog.Entry, kind: DecorKind)], toys: FriendsMask, lines: FriendsMask, hard: FriendsMask = FriendsMask(),
                reach: (@Sendable (Double, Double, Double) -> Bool)? = nil) -> Bool {
        guard !list.isEmpty, !list.contains(where: { $0.kind.hangs && $0.entry.isTop }) else { return false }
        if let w = list.filter({ $0.kind.hangs }).map({ width($0.entry) }).min(),
           freeToy(width: w, in: toys, hard: hard, allowed: reach.map { r in { x, y in r(x, y, w) } }, step: w * 0.25) != nil { return false }
        if let l = list.filter({ !$0.kind.hangs }).min(by: { FriendsCells.band($0.entry).thick < FriendsCells.band($1.entry).thick }),
           freeLine(l.entry, limit: min(Self.shortest, limit(l.entry, kind: l.kind)), in: lines, hard: hard) != nil { return false }
        return true
    }

    /// свободная дуга для линии длиной до limit: поперёк ёлки, концы на ветках, середина чуть провисает
    func freeLine(_ e: Catalog.Entry, limit: Double, in mask: FriendsMask, hard: FriendsMask = FriendsMask()) -> [Int]? {
        guard let top = shape.edges.first?.t, let low = shape.edges.last?.t else { return nil }
        let band = FriendsCells.band(e)
        var best: (path: [Int], score: Double)?
        for u in stride(from: 0.16, through: 0.94, by: 0.03) {
            let t = top + (low - top) * u, half = shape.half(at: t) * 0.9, len = min(limit, half * 2)
            guard len > 0.08 else { continue }
            for shift in stride(from: -1.0, through: 1.0, by: 0.25) {
                for tilt in [-0.1, 0.0, 0.1] {
                    let a = shape.cx + (half - len / 2) * shift - len / 2, y = shape.sceneY(t) / TreeShape.sceneAspect
                    let pts = (0...8).map { i -> LinePoint in
                        let k = Double(i) / 8
                        return LinePoint(x: a + len * k, y: y + len * 0.12 * sin(k * .pi) + len * tilt * (k - 0.5))
                    }
                    let path = LinePath.finished(pts, limit: limit), c = FriendsCells.line(path, thick: band.thick, drop: band.drop)
                    guard FriendsCells.fits(c, hangs: false, in: mask, hard: hard) else { continue }
                    let score = Double(mask.hits(c)) / Double(max(1, c.count)) * 3 + abs(u - 0.55)
                    if best == nil || score < best!.score { best = (path, score) }
                }
            }
        }
        return best?.path
    }
}
