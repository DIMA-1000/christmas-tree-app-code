import Foundation

/// Повешенное на общей ёлке — в обычные вещи движка (DecorItem, Strand), чтобы её рисовали те же SceneView и Snapshot.
/// Чужие данные приходят с сервера: всё подрезается до разумных пределов
enum FriendsScene {
    /// постоянный номер вещи по uid: та же игрушка на всех экранах и в ролике — тот же вид, то же качание
    static func id(_ uid: String) -> UUID {
        var a: UInt64 = 0xcbf2_9ce4_8422_2325, b: UInt64 = 0x84222325_cbf29ce4
        for c in uid.utf8 {
            a = (a ^ UInt64(c)) &* 0x100_0000_01b3
            b = (b ^ UInt64(c)) &* 0x100_0000_01b3 ^ (a >> 29)
        }
        let x = withUnsafeBytes(of: a.bigEndian) { Array($0) } + withUnsafeBytes(of: b.bigEndian) { Array($0) }
        return UUID(uuid: (x[0], x[1], x[2], x[3], x[4], x[5], x[6], x[7], x[8], x[9], x[10], x[11], x[12], x[13], x[14], x[15]))
    }

    /// игрушки не крупнее этого (доли ширины сцены)
    static let widest = 0.2
    /// точек в линии не больше
    static let points = 400

    static func item(_ p: FriendsPlacement) -> DecorItem? {
        guard p.kind.hangs, let x = p.x, let y = p.y, let w = p.width else { return nil }
        let i = DecorItem(id: id(p.uid), art: p.art, top: p.top, x: x, y: y, width: min(widest, w), angle: p.angle ?? 0).clamped()
        return i
    }

    static func strand(_ p: FriendsPlacement) -> Strand? {
        guard !p.kind.hangs, var path = p.path, path.count >= 4 else { return nil }
        // точки — внутри сцены с запасом: огромная рамка линии съела бы память
        let u = LinePath.unit
        if path.count > points * 2 { path = Array(path.prefix(points * 2)) }
        if path.count % 2 == 1 { path.removeLast() }
        path = path.indices.map { i in min(Int(u * (i % 2 == 0 ? 1.1 : 1.75)), max(Int(-u * 0.1), path[i])) }
        return Strand(id: id(p.uid), kind: p.kind, art: p.art, path: path)
    }

    /// Что рисуется на экране украшения: моё (принятое сервером и ещё в пути) и верхушка — её видят все, сменить может любой (моя в пути новее).
    /// Чужие вещи — сюрприз до финала (владелец 24.12, 04:50): их видно только серыми занятыми местами (zones). Сервер сборки 54 (2b0bffc)
    /// присылал всё всем — приложение всё равно рисует только своё
    static func mine(_ s: FriendsState, outbox: [FriendsPlacement]) -> [FriendsPlacement] {
        let mineTop = outbox.contains { $0.top }
        return s.placements.filter { $0.no == nil || $0.no == s.me.no || ($0.top && !mineTop) } + outbox
    }

    /// Занятые клетки. busy — всё (моё, чужое, моё в пути): «место занято» и серое на ёлке; others — без моего (финал: серые пятна тают)
    static func zones(_ s: FriendsState, mine: [FriendsPlacement]) -> (toys: FriendsMask, lines: FriendsMask, others: FriendsSpots) {
        let toys = FriendsMask(base64: s.toys), lines = FriendsMask(base64: s.lines)
        var t = toys, l = lines, o = FriendsSpots(toys: toys, lines: lines)
        for p in mine {
            if p.kind.hangs { t.insert(p.cells); o.toys.remove(p.cells) } else { l.insert(p.cells); o.lines.remove(p.cells) }
        }
        // р10: сервер прислал чужое отдельно — оно и есть серое (вычитание теряло чужие клетки под моими: телефон пускал, сервер — 409)
        if let ot = s.otherToys, let ol = s.otherLines { o = FriendsSpots(toys: FriendsMask(base64: ot), lines: FriendsMask(base64: ol)) }
        // верхушку видно саму, и сервер её не проверяет: под ней серого нет (и чужой, пока моя в пути)
        for p in s.placements where p.top { o.toys.remove(p.cells) }
        return (t, l, o)
    }

    /// Серое на ёлке «С друзьями» (владелец 24.12, 04:50): занятые места всех — видны всегда, пока украшают (не только пока несёшь игрушку),
    /// появляются сразу, как сервер разослал новую вещь; чуть темнее сборки 53; ровно клетки вещи (ширина = сама вещь).
    /// Вид того, что в руке, — strength (поверх), другой — faint. На экране сюда идут только чужие клетки (zones.others): своё видно само, без серого ореола
    static func shade(toys: FriendsMask, lines: FriendsMask, holdingToy: Bool, decorating: Bool) -> [TakenInput] {
        guard decorating else { return [] }
        return [TakenInput(mask: holdingToy ? lines : toys, hangs: !holdingToy, strength: FriendsSpots.faint, dark: true),
                TakenInput(mask: holdingToy ? toys : lines, hangs: holdingToy, strength: FriendsSpots.strength, dark: true)].filter { !$0.mask.isEmpty }
    }

    /// ёлка из списка повешенного, в его порядке; неизвестные картинки и повторы выпадают
    static func scene(tree: String, _ list: [FriendsPlacement], catalog: Catalog) -> SceneState {
        var s = SceneState(tree: tree), seen = Set<String>()
        for p in list where seen.insert(p.uid).inserted {
            if let i = item(p) { s.items.append(i) } else if let l = strand(p) { s.strands.append(l) }
        }
        return catalog.cleaned(s)
    }

    /// своя игрушка или линия — в повешенное (клетки считает FriendsCells)
    static func placement(_ piece: FriendsPiece, item i: DecorItem) -> FriendsPlacement {
        FriendsPlacement(uid: piece.uid, kind: piece.kind, art: piece.art, top: piece.top, x: i.x, y: i.y, width: i.width, angle: i.angle,
                         path: nil, cells: FriendsCells.toy(x: i.x, y: i.y, width: i.width), free: piece.free)
    }

    /// shape — ёлка: р8, клетки там, где линия ляжет на ветки (Taken.cells); nil — по точкам пальца
    static func placement(_ piece: FriendsPiece, path: [Int], band: (thick: Double, drop: Double), shape: TreeShape? = nil) -> FriendsPlacement {
        FriendsPlacement(uid: piece.uid, kind: piece.kind, art: piece.art, path: path, cells: Taken.cells(path, kind: piece.kind, band: band, shape: shape), free: piece.free)
    }
}
