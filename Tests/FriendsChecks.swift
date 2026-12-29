import Foundation

// Ёлка с друзьями: клетки, размеры, порядок, раскладка (App/Friends/*/Logic)
func friendsChecks(_ cat: Catalog, _ check: (Bool, String) -> Void) {
    // маска: младший бит первым, base64 туда и обратно
    var m = FriendsMask([0, 9, FriendsMask.count - 1])
    check(m.bytes[0] == 1 && m.bytes[1] == 2 && m[9] && !m[8] && FriendsMask(base64: m.base64) == m, "маска: порядок битов")
    m.remove([9]); check(!m[9] && m[0] && FriendsMask(base64: "%%%").isEmpty && !m[-1] && !m[FriendsMask.count], "маска: снять, битая строка, края")

    // игрушка: круг 0.62 половины ширины, клетки вокруг середины
    let t = FriendsCells.toy(x: 0.5, y: 0.5, width: 0.09)
    check((4...9).contains(t.count) && t.contains(40 * 48 + 24) && t.allSatisfy { abs($0 % 48 - 24) <= 2 && abs($0 / 48 - 40) <= 2 }, "клетки игрушки \(t.count)")
    check(FriendsCells.toy(x: 0.5, y: 0.5, width: 0.01).count == 1 && FriendsCells.toy(x: 2, y: 2, width: 0.1).isEmpty && FriendsCells.toy(x: .nan, y: 0.5, width: 0.1).isEmpty, "клетки: мелкая и мимо сцены")
    // линия: полоса без дыр толщиной в рисунок, лампочки ниже провода
    let flat = LinePath.pack([P(0.2, 0.8), P(0.8, 0.8)]), band = FriendsCells.line(flat, thick: 0.05)
    let cols = Set(band.map { $0 % 48 }), rows = Set(band.map { $0 / 48 })
    check(cols.isSuperset(of: Set(10...38)) && (2...4).contains(rows.count) && rows.contains(38), "полоса линии \(rows.sorted())")
    check(FriendsCells.line(flat, thick: 0.05, drop: 0.04).map { $0 / 48 }.min()! > rows.min()!, "лампочки ниже провода")
    if let g = cat.entries(.garland, tree: "modern").first, let s = cat.entries(.tinsel, tree: "modern").first {
        let a = FriendsCells.band(g), b = FriendsCells.band(s)
        check((0.04...0.07).contains(a.thick) && a.drop > 0 && (0.015...0.07).contains(b.thick) && b.drop == 0, "толщина гирлянды и мишуры \(a) \(b)")
    }
    // занято: игрушке — больше четверти, линии — больше трети
    let eight = Array(0..<8), twelve = Array(100..<112)
    check(FriendsCells.fits(eight, hangs: true, in: FriendsMask([0, 1])) && !FriendsCells.fits(eight, hangs: true, in: FriendsMask([0, 1, 2])), "игрушка: четверть")
    check(FriendsCells.fits(twelve, hangs: false, in: FriendsMask(100..<104)) && !FriendsCells.fits(twelve, hangs: false, in: FriendsMask(100..<105)) && !FriendsCells.fits([], hangs: true, in: FriendsMask()), "линия: треть")

    // размеры: одна ёлка на 25 — средний ползунок; на 110 чуть мельче, не мельче левого края
    let shape = cat.shape("modern"), few = FriendsFit(shape: shape, total: 25), full = FriendsFit(shape: shape, total: 110)
    check(few.scale == FriendsFit.middle && (0.55...0.65).contains(full.scale) && full.scale >= DecorScale.small, "размер игрушек \(few.scale) \(full.scale)")
    for tr in cat.trees {
        let f = FriendsFit(shape: tr.shape, total: 110), fill = Double(f.toys) * FriendsFit.fill * pow(0.155 * f.scale, 2) / FriendsFit.area(tr.shape)
        check(fill <= 0.5, "\(tr.id): игрушки закрывают \(Int(fill * 100)) % хвои")
    }
    if let g = cat.entries(.garland, tree: "modern").first, let s = cat.entries(.tinsel, tree: "modern").first {
        check(few.limit(g, kind: .garland) >= StrandSpec.limit(.garland) * 0.9 && few.limit(s, kind: .tinsel) >= StrandSpec.limit(.tinsel) * 0.85, "мало линий — почти обычный предел")
        let l = full.limit(g, kind: .garland)
        check(l < StrandSpec.limit(.garland) && l >= FriendsFit.shortest && StrandSpec.bulbs(l) >= 6, "110 предметов — гирлянда короче: \(StrandSpec.bulbs(l)) лампочек")
    }
    // р8 (владелец 24.12): одна мишура или гирлянда за раз — вдвое длиннее прежнего предела (не длиннее обычного), кусок тот же
    for tr in cat.trees {
        let f = FriendsFit(shape: tr.shape, total: 110)
        for k in [DecorKind.tinsel, .garland] {
            for e in cat.entries(k, tree: tr.id) {
                let normal = StrandSpec.limit(k), thick = FriendsCells.band(e).thick
                let before = min(normal, max(min(FriendsFit.shortest, normal), FriendsFit.lineCover * FriendsFit.area(tr.shape) / Double(f.lines) / thick))
                let now = f.limit(e, kind: k)
                if abs(now - min(normal, before * 2)) > 1e-9 || now < before * 1.5 && before * 2 <= normal { check(false, "\(tr.id) \(e.id): линия за раз \(now), была \(before) — нужна вдвое длиннее") }
            }
        }
    }
    // путь линии не длиннее, чем примет сервер (MAX_PATH 200 чисел): извилистая длинная линия упрощается, концы на месте
    var wiggle: [LinePoint] = [], wx = 0.2, wd = 1.0
    for i in 0..<1000 { wiggle.append(LinePoint(x: wx, y: 0.9 + (i % 2 == 0 ? 0.0065 : -0.0065) + Double(i) * 0.0002)); wx += 0.0065 * wd; if wx > 0.8 || wx < 0.2 { wd = -wd } }
    let packed = LinePath.finished(wiggle, limit: 3), cut = LinePath.capped(packed, most: FriendsFit.mostPath)
    check(packed.count > FriendsFit.mostPath && cut.count <= FriendsFit.mostPath && cut.prefix(2) == packed.prefix(2) && cut.suffix(2) == packed.suffix(2)
          && LinePath.capped(cut, most: FriendsFit.mostPath) == cut, "длинная извилистая линия «С друзьями»: \(packed.count) → \(cut.count) чисел (сервер до 200)")
    if let top = cat.entries(.toy, tree: "modern").first(where: \.isTop) {
        let c = full.crown(top), w = (top.width ?? 0.17) * DecorScale.big
        check(abs(c.width - w) < 1e-9 && abs(c.x - shape.tip.x) < 1e-9 && abs(c.y - (shape.tip.y - w * 0.6 * ((top.sit ?? 0.97) - 0.5) + TreeShape.topperSeat)) < 1e-9, "верхушка садится как в обычном режиме")
    }
    let mid = full.spot(x: shape.cx, y: shape.sceneY(0.5), width: 0.09)
    check(mid != nil && full.spot(x: 0.02, y: shape.sceneY(0.2), width: 0.09) == nil && full.spot(x: shape.cx, y: 0.999, width: 0.09) == nil, "игрушка мимо ёлки")
    check((full.spot(x: shape.cx, y: shape.top, width: 0.09)?.y ?? 0) > shape.tip.y + TreeShape.topperSeat, "макушка остаётся верхушке")

    // 30 человек вешают 110 украшений вслепую, видя только серые пятна: почти всё находит место. Самые тесные ёлки
    for tr in cat.trees where tr.id == "retro" || tr.id == "white" {
        let f = FriendsFit(shape: tr.shape, total: 110), set = cat.tree(tr.id)
        let toys = cat.entries(.toy, tree: tr.id).filter { !$0.isTop }, gar = cat.entries(.garland, tree: tr.id), tin = cat.entries(.tinsel, tree: tr.id)
        var deck: [(Catalog.Entry, DecorKind)] = []
        for i in 0..<14 { deck.append((gar[i % gar.count], .garland)) }
        for i in 0..<9 { deck.append((tin[i % tin.count], .tinsel)) }
        let hearts = cat.common.filter { $0.parts == nil }
        for i in 0..<86 { deck.append((i < 11 ? hearts[i % hearts.count] : toys[i % toys.count], .toy)) }
        var seed: UInt64 = 7
        for i in stride(from: deck.count - 1, to: 0, by: -1) { seed = seed &* 6364136223846793005 &+ 1442695040888963407; deck.swapAt(i, Int(seed >> 33) % (i + 1)) }
        var toyMask = FriendsMask(), lineMask = FriendsMask(), hung = 0, missT = 0, missL = 0
        for (e, k) in deck {
            if k == .toy {
                let w = f.width(e)
                guard let p = f.freeToy(width: w, in: toyMask) else { missT += 1; continue }
                toyMask.insert(FriendsCells.toy(x: p.x, y: p.y, width: w)); hung += 1
            } else {
                // р8 (владелец 24.12): линия за раз вдвое длиннее; где на полную длину уже тесно — человек ведёт короче (как раньше)
                guard let path = f.freeLine(e, limit: f.limit(e, kind: k), in: lineMask) ?? f.freeLine(e, limit: min(FriendsFit.shortest, f.limit(e, kind: k) / FriendsFit.stroke), in: lineMask) ?? f.freeLine(e, limit: 0.2, in: lineMask) else { missL += 1; continue }
                let b = FriendsCells.band(e); lineMask.insert(FriendsCells.line(path, thick: b.thick, drop: b.drop)); hung += 1
            }
        }
        // р8 (владелец 24.12): линии вдвое длиннее — на самой тесной ёлке (retro) последним 4–5 линиям места уже нет
        // (игра закончится по «места больше нет»); игрушки помещаются все
        check(hung >= 103 && missT == 0 && set.id == tr.id, "\(tr.id): из 109 нашли место \(hung), нет места игрушкам \(missT), линиям \(missL)")
    }

    // своё и чужое: постоянные номера, подрезанные данные с сервера
    check(FriendsScene.id("a1") == FriendsScene.id("a1") && FriendsScene.id("a1") != FriendsScene.id("a2") && Set((0..<500).map { FriendsScene.id("u\($0)") }).count == 500, "номера по uid")
    let wild = FriendsPlacement(uid: "w", kind: .garland, art: "gar_01", path: [Int](repeating: 999_999_999, count: 2001) + [-5], cells: [])
    let ws = FriendsScene.strand(wild)
    check(ws != nil && ws!.path.count == FriendsScene.points * 2 && ws!.path.allSatisfy { abs($0) <= 3500 }, "чужая линия подрезана")
    let big = FriendsPlacement(uid: "b", kind: .toy, art: "toy_01", x: 0.5, y: 0.5, width: 5, cells: [])
    let ghost = FriendsPlacement(uid: "g", kind: .toy, art: "toy_99", x: 0.5, y: 0.5, width: 0.1, cells: [])
    let sc = FriendsScene.scene(tree: "modern", [big, big, ghost, wild], catalog: cat)
    check(sc.items.count == 1 && sc.items[0].width == FriendsScene.widest && sc.strands.count == 1, "сцена из повешенного")
    // 22.12: особенные ёлки (white, candy) с друзьями — набор modern целиком; на общей ёлке видно всё выданное, не только первые три каждого вида
    for tr in cat.trees {
        var list: [FriendsPlacement] = [], n = 0
        for k in DecorKind.allCases {
            for e in cat.entries(k, tree: tr.id) {
                for art in k.hangs ? (e.pieces.isEmpty ? [e.id] : e.pieces) : [e.id] {
                    n += 1
                    list.append(k.hangs ? FriendsPlacement(uid: "u\(n)", kind: k, art: art, top: e.isTop, x: 0.5, y: 0.5, width: 0.1, cells: [])
                                        : FriendsPlacement(uid: "u\(n)", kind: k, art: art, path: [100, 100, 900, 900], cells: []))
                }
            }
        }
        let whole = FriendsScene.scene(tree: tr.id, list, catalog: cat)
        check(n > 30 && whole.items.count + whole.strands.count == n, "\(tr.id): с друзьями видно все выданные украшения \(whole.items.count + whole.strands.count) из \(n)")
    }
    check(cat.tree("white").set == "modern" && cat.tree("candy").set == "modern" && cat.tree("white").extra == true && cat.tree("candy").extra == true, "особенные ёлки — набор modern")

    // очередь: принятое уходит, финал и чужая ёлка — всё сгорает
    let piece = FriendsPiece(uid: "p1", kind: .toy, art: "toy_01", top: false), other = FriendsPiece(uid: "p2", kind: .toy, art: "toy_02", top: false)
    let me = FriendsMember(no: 1, emblem: "lx_s01", done: false)
    var st = FriendsState(id: "t", code: "12345", tree: "modern", phase: .decorating, now: 0, lobbyEnds: 0, endsAt: nil, finishedAt: nil, owner: true, me: me, members: [me],
                          hand: [piece, other], placements: [], toys: "", lines: "", hung: 0, total: 2, rev: 1)
    var box = FriendsOutbox(tree: "t")
    box.add(FriendsScene.placement(piece, item: DecorItem(art: "toy_01", x: 0.5, y: 0.5, width: 0.1)))
    box.add(FriendsScene.placement(piece, item: DecorItem(art: "toy_01", x: 0.4, y: 0.5, width: 0.1)))
    check(box.list.count == 1 && box.hand(st).map(\.uid) == ["p2"] && box.next?.uid == "p1" && !box.list[0].cells.isEmpty, "очередь: своё сразу не в полосе")
    box.done("p1"); box.settle(st)
    check(box.next == nil && box.has("p1"), "очередь: принято, ждём состояние")
    st.hand = [other]; st.placements = box.list; box.settle(st)
    check(box.isEmpty, "очередь: состояние пришло")
    box.add(FriendsScene.placement(other, item: DecorItem(art: "toy_02", x: 0.5, y: 0.5, width: 0.1))); st.phase = .finished; box.settle(st)
    check(box.isEmpty && box.tree == "t", "очередь: время вышло — сгорает")

    // повтор и ролик
    let order = FriendsReel.order([FriendsPlacement(uid: "c", kind: .toy, art: "", cells: [], seq: 3), FriendsPlacement(uid: "x", kind: .toy, art: "", cells: []),
                                   FriendsPlacement(uid: "a", kind: .toy, art: "", cells: [], seq: 1)])
    check(order.map(\.uid) == ["a", "c", "x"], "порядок по seq")
    let times = FriendsReel.times(110, from: FriendsReel.intro, to: FriendsReel.build)
    check(times.first == 1 && zip(times, times.dropFirst()).allSatisfy { $0 <= $1 } && times.last! + FriendsReel.pop <= FriendsReel.build + 1e-9, "время появления")
    check((0..<30).map(FriendsFrameLayout.label).allSatisfy { !$0.contains("4") } && FriendsFrameLayout.label(0) == "1" && FriendsFrameLayout.label(3) == "5" && FriendsFrameLayout.label(29) == "33", "номера друзей без 4")
    check(FriendsReel.times(1, from: 1, to: 12) == [1] && FriendsReel.times(0, from: 1, to: 12).isEmpty && FriendsReel.frames == 540, "один, ни одного, кадры")
    check(FriendsReel.shown(times, at: 0.5) == 0 && FriendsReel.shown(times, at: FriendsReel.build) == 110 && FriendsReel.shown(times, at: times[40]) == 41, "сколько видно")
    let steps = FriendsReel.steps(times, every: 0.1)
    check(steps.last?.upTo == 110 && zip(steps, steps.dropFirst()).allSatisfy { $1.at - $0.at >= 0.1 - 1e-9 } && steps.count >= 50, "пачки повтора \(steps.count)")
    check(FriendsReel.badgeAlpha(age: -1, life: 1) == 0 && FriendsReel.badgeAlpha(age: 0.5, life: 1) == 1 && FriendsReel.badgeAlpha(age: 1, life: 1) == 0, "значок автора")
    check(abs(FriendsReel.grow(1) - 1) < 1e-9 && FriendsReel.grow(0) == 0 && (0...1.2).contains(FriendsReel.grow(0.7)), "рост игрушки")
    let b = FriendsSalute.bursts(from: 12.2)
    check(b.last!.t + FriendsSalute.life < FriendsReel.seconds + 1 && FriendsSalute.sparks(b[0], at: 12, aspect: 0.56).isEmpty && FriendsSalute.sparks(b[0], at: 13, aspect: 0.56).allSatisfy { (0...1).contains($0.x) && (0...1).contains($0.y) }, "салют в кадре")

    // ролик эпизодами: этапы по 5 минут, вещи по порядку, последняя долетает до финала
    let film0 = FriendsReel.intro + 0.4
    check(FriendsEpisodes.seconds(endsAt: 4_000_000, finishedAt: 4_000_000 - 120_000) == 1680 && FriendsEpisodes.seconds(endsAt: nil, finishedAt: nil) == 1800, "время украшения")
    check(FriendsEpisodes.step(1800) == 300 && FriendsEpisodes.step(480) == 120 && FriendsEpisodes.step(30) == 60, "шаг этапа")
    let ep = FriendsEpisodes.make(count: 110, seconds: 1680, from: film0, to: FriendsReel.build)
    check(ep.episodes.map(\.clock) == [0, 300, 600, 900, 1200, 1500] && ep.episodes.last?.upTo == 110 && ep.starts.count == 110, "этапы 0:00…25:00")
    check(zip(ep.starts, ep.starts.dropFirst()).allSatisfy { $0 <= $1 } && ep.starts.first! >= film0 && ep.starts.last! + FriendsEpisodes.fly <= FriendsReel.build + 1e-9, "вылеты по порядку и в срок")
    let sparse = FriendsEpisodes.make(count: 2, seconds: 1800, from: film0, to: FriendsReel.build)
    check(sparse.episodes.map(\.clock) == [300, 1200] && sparse.episodes[0].start == film0 && sparse.starts.count == 2, "пустые этапы пропущены")
    check(FriendsEpisodes.make(count: 0, seconds: 600, from: 1, to: 13).episodes.isEmpty && FriendsEpisodes.clock(300) == "5:00" && FriendsEpisodes.clock(1663) == "27:43", "подписи")
    check((0..<30).map { FriendsEpisodes.seat($0, of: 30) }.allSatisfy { (0.04...0.96).contains($0.x) && (0.15...0.82).contains($0.y) } && FriendsEpisodes.seat(0, of: 0) == (0.5, 1.03), "места друзей")
    check(FriendsEpisodes.arc((0, 1), (1, 1), lift: 0.5, at: 0) == (0, 1) && FriendsEpisodes.arc((0, 1), (1, 1), lift: 0.5, at: 1) == (1, 1) && FriendsEpisodes.ease(1) == 1, "дуга полёта")

    // свободный выбор (23.12): без покупки обычные открыты (и подарок toy_21), ретро и сердечки — нет; пара — половинки по очереди
    do {
        var p = FriendsPalette()
        p.fit(tree: "modern", limited: true, catalog: cat)
        let gift = cat.entries(.toy, tree: "modern", set: "modern").first { $0.id == "toy_21" }
        check(gift.map { p.choose(.toy, $0, catalog: cat) } == true && p.pieces.first?.art == "toy_21" && p.pieces.first?.free == true, "подарок toy_21 открыт без покупки")
        let retro = cat.entries(.toy, tree: "modern", set: "retro").first, heart = cat.entries(.heart, tree: "modern").first
        check(retro.map { p.choose(.toy, $0, catalog: cat) } == false && heart.map { p.choose(.heart, $0, catalog: cat) } == false && p.pieces.first?.art == "toy_21", "ретро и сердечки без покупки закрыты")
        var q = FriendsPalette()
        q.fit(tree: "retro", limited: true, catalog: cat)
        let own = cat.entries(.toy, tree: "retro", set: "retro").first, other = cat.entries(.toy, tree: "retro", set: "modern").first
        check(own.map { q.choose(.toy, $0, catalog: cat) } == false && other.map { q.choose(.toy, $0, catalog: cat) } == true, "ретро-ёлка: свои ретро закрыты, обычные открыты")
        q.fit(tree: "retro", limited: false, catalog: cat)
        check(own.map { q.choose(.toy, $0, catalog: cat) } == true && heart.map { q.choose(.heart, $0, catalog: cat) } == true, "после покупки открыто всё")
        if let pair = cat.entries(.pair, tree: "modern", set: "modern").first(where: { $0.pieces.count == 2 }) {
            var r = FriendsPalette()
            r.fit(tree: "modern", limited: true, catalog: cat)
            r.choose(.pair, pair, catalog: cat)
            let a = r.pieces.first, b = a.flatMap { r.renew($0.uid) }.flatMap { _ in r.pieces.first }
            check(a?.art == pair.pieces[0] && b?.art == pair.pieces[1] && a?.uid != b?.uid, "пара: половинки по очереди, новый uid")
        }
        p.fit(tree: "retro", limited: true, catalog: cat)
        check(p.pieces.isEmpty, "другая ёлка — выбор заново")
    }

    // раскладка на всех iPhone (р7, владелец): ёлка ровно по середине, выше и крупнее, над стеклом; сверху капсул времени и счёта нет —
    // 7 плиток справа подняты вровень с верхом столбика друзей слева
    let phones: [(CGSize, CGFloat, CGFloat)] = [(CGSize(width: 320, height: 568), 20, 0), (CGSize(width: 375, height: 667), 20, 0), (CGSize(width: 375, height: 812), 50, 34),
                                                (CGSize(width: 390, height: 844), 47, 34), (CGSize(width: 393, height: 852), 59, 34), (CGSize(width: 430, height: 932), 59, 34), (CGSize(width: 440, height: 956), 62, 34)]
    for (size, top, bottom) in phones {
        let L = FriendsLayout(size: size, top: top, bottom: bottom), F = L.frame, R = L.rail, D = L.deck, n = "\(Int(size.width))×\(Int(size.height))"
        check(R.rail.minY == F.columnTop.rounded() && R.rail.maxY <= D.top && R.left >= size.width - R.card - 7 && F.columnBottom + 8 <= D.top, "\(n): 7 плиток справа вровень со столбиком друзей \(R.rail)")
        // р7 (п.5–7): иконки столбика на 10 % меньше ряда (ряд прежний); «‹» — в самом низу столбика, столбик сразу под рядом;
        // снежинки и подарок слева правее столбика: р8 (владелец 24.12) — плашка снега с полями и подарок ровно шириной «‹», одним ровным столбиком
        let lastTile = F.down > 0 ? F.columnTile(F.down - 1).y + F.columnSide / 2 : F.columnTop
        check(F.columnSide == (F.tile * 0.9).rounded() && F.tile == (size.height <= 667 ? 36 : 64) && F.columnTop <= F.rowBottom + F.gap * 2 && F.down >= 5
              && F.back.y - F.backDisc / 2 >= lastTile && F.back.x == F.columnX && F.columnBottom == F.back.y + F.backDisc / 2, "\(n): столбик друзей, «‹» внизу \(F.back)")
        check(LeftColumn.plateWidth(disc: F.snowDisc) == F.backDisc && F.giftSide == F.backDisc && F.keys.width == F.backDisc && F.keys.minX >= F.edge + F.columnSide + 4
              && F.keys.minY == F.columnTop && F.keys.maxY <= F.columnBottom && L.keep.contains(F.keys.insetBy(dx: -2, dy: -2)), "\(n): снег и подарок размером с «‹» \(F.keys)")
        // р7 (п.8, 9): низ столбика игрушек примерно вровень с низом столбика друзей (± пол-плитки), плитки чуть меньше прежних, не меньше 44;
        // внизу справа у ёлки две ячейки свободны; рамка вдвое толще; несомое улетает обратно в плитку в рамке
        // SE крупно (320): столбик друзей короткий — там низ ниже и плитки чуть меньше (38), но две нижние ячейки всё равно свободны
        check((size.width < 350 || abs(R.rail.maxY - F.columnBottom) <= R.card / 2 + 8) && R.card >= (size.width < 350 ? 36 : 44) && R.card <= (size.width * 0.168).rounded() && D.top - R.rail.maxY >= (R.card + R.gap) * 2 - 1
              && ControlsRailLayout.ring == 6 && R.rail.contains(R.framePoint), "\(n): столбик игрушек \(R.card) низ \(R.rail.maxY) ~ \(F.columnBottom)")
        // ёлка выше и крупнее прежней (р7): ширина сцены больше прежних 306 / 370 / 434 на SE / 15 / 17 Pro Max, макушка под самым рядом плиток
        let mshape = cat.shape("modern"), m = L.scene(mshape), mcrown = m.minY + CGFloat(FriendsLayout.crownTop(mshape)) * m.height
        let need: CGFloat = size.width < 350 ? 260 : size.height <= 667 ? 320 : size.width >= 440 ? 455 : size.width >= 390 ? 395 : 340
        check(m.width >= need && mcrown <= F.up + 6, "\(n): ёлка крупно \(m.width) ≥ \(need), макушка \(mcrown)")
        for tr in cat.trees where Catalog.together(tr) {
            let s = tr.shape, r = L.scene(s)
            let crown = r.minY + CGFloat(FriendsLayout.crownTop(s)) * r.height
            let left = r.minX + CGFloat(s.cx - s.far * s.width) * r.width, right = r.minX + CGFloat(s.cx + s.far * s.width) * r.width
            // ровно по середине экрана; верхняя часть не под плитками справа, макушка не под снегом; нижние ветки — чуть выше стекла, кончики на экране
            let axis = r.minX + CGFloat(s.cx) * r.width, lowBranch = r.minY + CGFloat(TreeFit.low(s)) * r.height
            check(abs(axis - size.width / 2) < 0.01 && crown >= F.up - 0.5 && TreeFit.fits(s, r, size: size, keep: L.treeKeep, soft: L.treeSoft)
                  && lowBranch <= D.top && left >= 0 && right <= size.width && r.height > size.height * 0.5, "\(n) \(tr.id): ёлка по середине, верх не под кнопками, над стеклом \(r)")
            // нижние ветки заходят под иконки друзей слева лишь чуть: примерно до середины иконки (у низа столбика)
            let atLow = TreeFit.span(s, in: r, to: F.columnBottom)
            check(atLow.left >= F.columnX - 2, "\(n) \(tr.id): ветки под иконками чуть \(atLow.left)")
            let f = L.finale(s), ff = f.minY + CGFloat(s.bottom) * f.height
            check(ff <= L.keysY.0 - L.keyHeight / 2 && f.minY + CGFloat(FriendsLayout.crownTop(s)) * f.height >= L.back.y, "\(n) \(tr.id): финал")
        }
        check(L.stripY + L.card / 2 <= size.height - bottom && L.card >= 70, "\(n): прежняя полоса")
    }
    friendsSpotsChecks(check)
}

// Ёлка с друзьями: чужие места пятнами
func friendsSpotsChecks(_ check: (Bool, String) -> Void) {
    check(FriendsSpots.pixels(FriendsMask(), strength: 1) == nil, "пятна: пустая маска — без картинки")
    // игрушка средней величины: заметное пятно посередине, мягкий край, далеко пусто
    let one = FriendsSpots.pixels(FriendsMask(FriendsCells.toy(x: 0.5, y: 0.5, width: 0.09)), strength: 0.6)
    // 23.12: картинка вчетверо крупнее сетки — края круглые; середина плотная, край тает, далеко пусто
    let w = one?.width ?? 0, a = { (x: Int, y: Int) -> UInt8 in one?.rgba[(y * w + x) * 4 + 3] ?? 0 }
    let mid = a(96, 160), edge = a(96, 160 + 10)
    check(one != nil && w == 192 && one?.height == 320 && mid > 60 && mid <= 154 && edge < mid && a(0, 0) == 0 && a(96, 160 + 32) == 0, "пятно игрушки: середина \(mid), край \(edge)")
    let all = FriendsSpots.pixels(FriendsMask(0..<FriendsMask.count), strength: 2)
    check(all.map { p in stride(from: 3, to: p.rgba.count, by: 4).allSatisfy { p.rgba[$0] <= 255 && p.rgba[$0 - 1] <= p.rgba[$0] } } ?? false, "пятна: цвет не ярче прозрачности")
}
