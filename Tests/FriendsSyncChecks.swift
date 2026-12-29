import Foundation

// Два телефона в одной ёлке «С друзьями». Владелец 24.12 (04:50): чужие вещи до финала НЕ видны (сюрприз), видны серые занятые места
// всех вещей — сразу и всё время, чуть темнее, шириной ровно в саму вещь. Финал раскрывает всё.
// Здесь: ответ сервера разбирается (FriendsWire); на ёлку идёт только моё и верхушка (FriendsScene.mine) — даже если сервер (сборка 54, 2b0bffc)
// прислал всё; серое (FriendsScene.zones/shade) лежит ровно под чужими вещами; длинные линии в пределах сервера (MAX_PATH 200, MAX_CELLS 600)
func friendsSyncChecks(_ cat: Catalog, _ check: (Bool, String) -> Void) {
    let tree = "modern", shape = cat.shape(tree), fit = FriendsFit(shape: shape, total: 110)
    guard let toy = cat.entries(.toy, tree: tree).first(where: { !$0.isTop }), let top = cat.entries(.toy, tree: tree).first(where: \.isTop),
          let pair = cat.entries(.pair, tree: tree).first(where: { $0.pieces.count == 2 }), let heart = cat.entries(.heart, tree: tree).first,
          let retro = cat.entries(.toy, tree: tree, set: "retro").first(where: { !$0.isTop }), let retroTin = cat.entries(.tinsel, tree: tree, set: "retro").first,
          let gar = cat.entries(.garland, tree: tree).first, let tin = cat.entries(.tinsel, tree: tree).first else { check(false, "синхрон: каталог"); return }

    // линии, как их пишет телефон: длинная волна по всей ширине (предел длины), вертикальная мишура (ярусы), ретро-мишура
    func stroke(_ e: Catalog.Entry, _ kind: DecorKind, _ pts: [LinePoint]) -> [Int] { LinePath.capped(LinePath.finished(pts, limit: fit.limit(e, kind: kind)), most: FriendsFit.mostPath) }
    let across = (0..<300).map { i in LinePoint(x: 0.15 + Double(i) * 0.0025, y: 0.95 + 0.02 * sin(Double(i) / 5)) }
    let down = (0..<120).map { i in LinePoint(x: 0.5 + 0.004 * sin(Double(i)), y: 0.55 + Double(i) * 0.006) }
    let gPath = stroke(gar, .garland, across), tPath = stroke(tin, .tinsel, across.map { LinePoint(x: $0.x, y: $0.y + 0.2) })
    let vPath = stroke(tin, .tinsel, down), rPath = stroke(retroTin, .tinsel, across.map { LinePoint(x: $0.x, y: $0.y + 0.35) })
    let cells = { (p: [Int], e: Catalog.Entry, k: DecorKind) in Taken.cells(p, kind: k, band: FriendsCells.band(e), shape: shape) }

    // чужое (no 1) — так слал сервер сборки 54 (2b0bffc): все размещения по seq; я — no 2. Новый сервер шлёт чужое только масками (ниже)
    struct Wire: Encodable {
        var uid: String, kind: String, art: String, top = false
        var x: Double? = nil, y: Double? = nil, width: Double? = nil, angle: Double? = nil
        var path: [Int]? = nil, cells: [Int], seq: Int, no: Int, free = true
    }
    let w = 0.11
    let list: [Wire] = [
        Wire(uid: "f-toy", kind: "toy", art: toy.id, x: 0.42, y: 0.6, width: w, angle: 3, cells: FriendsCells.toy(x: 0.42, y: 0.6, width: w), seq: 1, no: 1),
        Wire(uid: "f-pair", kind: "pair", art: pair.pieces[0], x: 0.5, y: 0.7, width: w, angle: 0, cells: FriendsCells.toy(x: 0.5, y: 0.7, width: w), seq: 2, no: 1),
        Wire(uid: "f-heart", kind: "heart", art: heart.pieces.first ?? heart.id, x: 0.55, y: 0.5, width: w, angle: 0, cells: FriendsCells.toy(x: 0.55, y: 0.5, width: w), seq: 3, no: 1),
        Wire(uid: "f-retro", kind: "toy", art: retro.id, x: 0.35, y: 0.75, width: w, angle: 0, cells: FriendsCells.toy(x: 0.35, y: 0.75, width: w), seq: 4, no: 1),
        Wire(uid: "f-top", kind: "toy", art: top.id, top: true, x: 0.5, y: 0.08, width: 0.2, angle: 0, cells: [100], seq: 5, no: 1),
        Wire(uid: "f-gar", kind: "garland", art: gar.id, path: gPath, cells: cells(gPath, gar, .garland), seq: 6, no: 1),
        Wire(uid: "f-tin", kind: "tinsel", art: tin.id, path: tPath, cells: cells(tPath, tin, .tinsel), seq: 7, no: 1),
        Wire(uid: "f-tinv", kind: "tinsel", art: tin.id, path: vPath, cells: cells(vPath, tin, .tinsel), seq: 8, no: 1),
        Wire(uid: "f-tinr", kind: "tinsel", art: retroTin.id, path: rPath, cells: cells(rPath, retroTin, .tinsel), seq: 9, no: 1),
        Wire(uid: "m-toy", kind: "toy", art: toy.id, x: 0.6, y: 0.8, width: w, angle: 0, cells: FriendsCells.toy(x: 0.6, y: 0.8, width: w), seq: 10, no: 2)
    ]
    check(retro.id.contains("@retro") && retroTin.id.contains("@retro"), "синхрон: ретро с пометкой набора \(retro.id)")

    // пределы сервера: самые длинные линии телефона он принимает
    for l in list where l.path != nil {
        let p = l.path ?? []
        check(p.count >= 4 && p.count <= 200 && p.count % 2 == 0 && p.allSatisfy { abs($0) <= 8000 } && !l.cells.isEmpty && l.cells.count <= 600,
              "синхрон: \(l.uid) в пределах сервера: точек \(p.count), клеток \(l.cells.count)")
    }
    // худший палец: дрожащая линия с самой частой точкой на каждой ёлке — всё равно в пределах
    for t in cat.trees {
        let f = FriendsFit(shape: t.shape, total: 110)
        for k in [DecorKind.garland, .tinsel] {
            for e in cat.entries(k, tree: t.id) {
                var raw: [LinePoint] = [], x = 0.2, dir = 1.0
                for i in 0..<1000 { raw.append(LinePoint(x: x, y: 0.9 + (i % 2 == 0 ? 0.0065 : -0.0065) + Double(i) * 0.0002)); x += 0.0065 * dir; if x > 0.8 || x < 0.2 { dir = -dir } }
                // как FriendsPlay.lineEnd: р8 — линия вдвое длиннее, путь ужат до предела сервера
                let p = LinePath.capped(LinePath.finished(raw, limit: f.limit(e, kind: k)), most: FriendsFit.mostPath), c = Taken.cells(p, kind: k, band: FriendsCells.band(e), shape: t.shape)
                check(p.count <= 200 && c.count <= 600, "синхрон: \(t.id) \(e.id) дрожащая линия: точек \(p.count), клеток \(c.count)")
            }
        }
    }

    let enc = JSONEncoder()
    let body: [String: Any] = [
        "id": "t1", "code": "12356", "tree": tree, "phase": "decorating", "now": 1000, "lobbyEnds": 900, "endsAt": 5000, "owner": false,
        "me": ["no": 2, "emblem": "lx_s01", "done": false], "members": [["no": 1, "emblem": "lx_s02", "done": false], ["no": 2, "emblem": "lx_s01", "done": false]],
        "hand": [], "placements": list.map { (try? JSONSerialization.jsonObject(with: enc.encode($0))) ?? [:] },
        "toys": FriendsMask(list.filter { $0.path == nil }.flatMap(\.cells)).base64, "lines": FriendsMask(list.filter { $0.path != nil }.flatMap(\.cells)).base64, "hung": 10, "total": 110, "rev": 7, "free": true, "quota": 55, "left": 54, "paid": false
    ]
    guard let data = try? JSONSerialization.data(withJSONObject: ["state": body]), let s = FriendsWire.pushed(data) else { check(false, "синхрон: ответ сервера не разобран"); return }
    check(s.placements.map(\.uid) == list.map(\.uid) && s.placements.allSatisfy { $0.no != nil && $0.seq != nil }, "синхрон: все чужие размещения разобраны \(s.placements.map(\.uid))")
    check(s.placements.first { $0.uid == "f-gar" }?.path == gPath && s.placements.first { $0.uid == "f-heart" }?.kind == .heart
          && s.placements.first { $0.uid == "f-pair" }?.kind == .pair, "синхрон: вид и точки линии без изменений")

    // на ёлке — только моё и верхушка, даже если сервер прислал всё (сборка 54): чужие шары, пара, сердечко, ретро, гирлянда и мишура — сюрприз
    let mine = FriendsScene.mine(s, outbox: [])
    let scene = FriendsScene.scene(tree: tree, mine, catalog: cat)
    check(mine.map(\.uid) == ["f-top", "m-toy"] && scene.items.count == 2 && scene.strands.isEmpty, "сюрприз: на ёлке только моё и верхушка \(mine.map(\.uid))")
    // новый сервер: чужое — только маски; на ёлке то же самое
    var fresh = s
    fresh.placements = s.placements.filter { $0.no == s.me.no || $0.top }
    check(FriendsScene.mine(fresh, outbox: []).map(\.uid) == ["f-top", "m-toy"], "сюрприз: новый сервер — то же")

    // серое: занятые места всех вещей (и чужих) — ровно их клетки; своё тоже (под своей вещью)
    let z = FriendsScene.zones(fresh, mine: FriendsScene.mine(fresh, outbox: []))
    for l in list {
        let m = l.path == nil ? z.toys : z.lines
        check(l.cells.allSatisfy { m[$0] }, "серое под \(l.uid)")
        // моего нет среди тающих в финале, чужое — есть
        let o = l.path == nil ? z.others.toys : z.others.lines
        check(l.no == 2 ? l.cells.allSatisfy { !o[$0] } : l.cells.allSatisfy { o[$0] } || l.top, "финал: тает только чужое \(l.uid)")
    }
    // клеток серого не больше, чем у самих вещей (ширина = сама вещь, не шире)
    let all = Set(list.flatMap(\.cells))
    check((0..<FriendsMask.count).filter { z.toys[$0] || z.lines[$0] }.allSatisfy { all.contains($0) }, "серое не шире самих вещей")
    // видно всё время, пока украшают (не только пока несёшь): с игрушкой в руке и с линией — оба вида; в финале на ёлке серого нет
    for holding in [true, false] {
        let sh = FriendsScene.shade(toys: z.toys, lines: z.lines, holdingToy: holding, decorating: true)
        check(sh.count == 2 && sh.allSatisfy(\.dark) && sh.last?.strength == FriendsSpots.strength && sh.first?.strength == FriendsSpots.faint
              && sh.last?.mask == (holding ? z.toys : z.lines) && sh.first?.mask == (holding ? z.lines : z.toys), "серое всегда, в руке \(holding ? "игрушка" : "линия")")
    }
    check(FriendsScene.shade(toys: z.toys, lines: z.lines, holdingToy: true, decorating: false).isEmpty, "финал: серого под ёлкой нет")
    // на экране серое — только чужое (FriendsPlay.retake берёт zones.others): вокруг своей мишуры и игрушек серого ореола нет, под каждой чужой — есть
    let seen = FriendsScene.shade(toys: z.others.toys, lines: z.others.lines, holdingToy: true, decorating: true)
    for l in list where !l.top {
        // свой слой: игрушки — серое игрушек, линии — серое линий (своя игрушка может висеть на чужой линии — серое линии под ней остаётся)
        let layer = seen.first { $0.hangs == (l.path == nil) }
        let grey = l.cells.filter { layer?.mask[$0] == true }.count
        check(l.no == 2 ? grey == 0 : grey == l.cells.count, "серое на экране: \(l.no == 2 ? "своё без серого" : "чужое серым") \(l.uid) \(grey)/\(l.cells.count)")
    }
    // в линии точки рисунка — в клетках (серое ровно там, где чужая линия лежала бы у повесившего)
    for l in list where l.path != nil {
        let p = l.path ?? [], kind = DecorKind(rawValue: l.kind) ?? .tinsel, e = cat.entry(kind, l.art, tree: tree) ?? tin
        let drop = FriendsCells.band(e).drop, pts = StrandForm.shapes(p, kind: kind, shape: shape).flatMap { $0 }
        let inside = pts.filter { z.lines[Int(($0.y + drop) * 48) * 48 + Int($0.x * 48)] }.count
        check(!pts.isEmpty && Double(inside) >= Double(pts.count) * 0.97, "серое под чужой линией \(l.uid): \(inside) из \(pts.count)")
        check(cells(p, e, kind) == l.cells, "\(l.uid) клетки у всех одинаковые")
    }
    // вертикальная мишура ложится ярусами
    check(StrandForm.parts(vPath, kind: .tinsel, shape: shape).count >= 2, "вертикальная мишура ярусами")

    // финал: сервер шлёт всё — ролик и готовая ёлка рисуют всё точь-в-точь, по seq
    var end = s
    end.phase = .finished
    let whole = FriendsScene.scene(tree: tree, FriendsReel.order(end.placements), catalog: cat)
    check(whole.items.count == 6 && whole.strands.count == 4, "финал: игрушек \(whole.items.count) из 6, линий \(whole.strands.count) из 4")
    for l in list {
        let id = FriendsScene.id(l.uid)
        if let p = l.path {
            let st = whole.strands.first { $0.id == id }
            check(st?.path == p && st?.art == l.art && st?.kind.rawValue == l.kind, "финал: линия \(l.uid) точь-в-точь")
        } else {
            let i = whole.items.first { $0.id == id }
            check(i?.art == l.art && i?.x == l.x && i?.y == l.y && i?.width == min(FriendsScene.widest, l.width ?? 0) && i?.top == l.top, "финал: игрушка \(l.uid) точь-в-точь")
        }
    }

    // моё в пути: видно сразу (и серым); моя новая верхушка заменяет прежнюю чужую; принятое сервером не двоится
    let mineTop = FriendsPlacement(uid: "m-top", kind: .toy, art: top.id, top: true, x: 0.5, y: 0.08, width: 0.2, cells: [100], free: true)
    let mineLine = FriendsPlacement(uid: "m-gar", kind: .garland, art: gar.id, path: gPath.map { $0 + 10 }, cells: [1], free: true)
    let again = s.placements.first { $0.uid == "m-toy" }!
    let out = FriendsScene.mine(fresh, outbox: [mineTop, mineLine, again])
    let withOut = FriendsScene.scene(tree: tree, out, catalog: cat)
    check(withOut.items.filter(\.top).map(\.id) == [FriendsScene.id("m-top")] && withOut.items.count == 2 && withOut.strands.count == 1,
          "моё в пути, одна верхушка, без повторов")
    check(FriendsScene.zones(fresh, mine: out).lines[1], "моё в пути — сразу серым (место занято)")
    // сборки 50–53: по no берут своё и верхушку — с любым сервером то же
    check(s.placements.filter { $0.no == nil || $0.no == s.me.no || $0.top }.map(\.uid) == ["f-top", "m-toy"], "сборки 50–53 видят своё и верхушку")

    // серое в «С друзьями»: чуть темнее одиночного, заметнее; ширина — ровно занятые клетки (край на середине размытия)
    let light = FriendsSpots.tone(dark: false), dark = FriendsSpots.tone(dark: true)
    check(dark.r < light.r && dark.g < light.g && dark.b < light.b && FriendsSpots.strength > Taken.strength && FriendsSpots.faint < FriendsSpots.strength, "серое «С друзьями» темнее")
    let band = FriendsCells.band(tin), flat = LinePath.pack([LinePoint(x: 0.2, y: 1.0), LinePoint(x: 0.8, y: 1.0)])
    let rows = Set(FriendsCells.line(flat, thick: band.thick).map { $0 / 48 }).count
    if let px = FriendsSpots.pixels(FriendsMask(FriendsCells.line(flat, thick: band.thick)), strength: 1, dark: true) {
        let z = FriendsSpots.zoom, col = 24 * z
        let solid = (0..<px.height).filter { px.rgba[($0 * px.width + col) * 4 + 3] >= 128 }.count
        check(abs(solid - rows * z) <= z / 2 + 1, "серое линии шириной в её клетки: \(solid) точек, клеток \(rows)")
        // и ширина клеток — сама мишура (не вдвое шире): толщина полосы клеток около толщины рисунка
        let drawn = band.thick / FriendsCells.tinselBand, grey = Double(rows) / 48
        check(grey >= drawn * 0.6 && grey <= drawn * 1.6, "серое мишуры \(grey) при толщине \(drawn)")
    } else { check(false, "серое линии: нет картинки") }
}
