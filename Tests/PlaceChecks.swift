import Foundation

// р7 (п.18–22): занятые места ровно по вещи, притягивание к свободному месту, линии под ветками, конец «места нет», вместимость ёлок
func placeChecks(_ cat: Catalog, _ check: (Bool, String) -> Void) {
    // п.19: серое — ровно сами занятые клетки (не «куда середину новой не поставить»): от вещи в руке не зависит
    let wd = 0.12, one = Taken.toys([DecorItem(art: "toy_01", x: 0.5, y: 0.5, width: wd)])
    check(TakenInput(mask: one, size: wd, hangs: true, strength: Taken.strength).cells == one && TakenInput(mask: one, size: 0.3, hangs: false).cells == one,
          "занято: серое — сама игрушка, от вещи в руке не зависит")
    // мишура: ширина серой полосы — плотная часть рисунка (FriendsCells.tinselBand), в клетках сетки сцены — одинаково на любом телефоне
    for t in cat.entries(.tinsel, tree: "modern") + cat.entries(.tinsel, tree: "retro") {
        guard let tile = t.tile, tile.count == 2 else { continue }
        let b = FriendsCells.band(t), m = Taken.lines([Strand(kind: .tinsel, art: t.id, path: LinePath.pack([LinePoint(x: 0.2, y: 0.9), LinePoint(x: 0.8, y: 0.9)]))], band: { _ in b })
        let col = (0..<FriendsRules.gridH).filter { m[$0 * FriendsRules.gridW + 24] }.count, drawn = tile[1] * StrandSpec.tinselScale * Double(FriendsRules.gridW)
        check(col >= 1 && Double(col) <= drawn + 1 && Double(col) >= drawn * FriendsCells.tinselBand - 1.5, "\(t.id): серая полоса \(col) клеток при рисунке \(String(format: "%.1f", drawn)) — не шире самой мишуры")
    }
    // р8: светлое и полупрозрачное, как в сборке 50; край короткий — ширина серого как у самой вещи
    if let px = FriendsSpots.pixels(one, strength: Taken.strength) {
        let a = { (x: Int) -> Int in Int(px.rgba[(160 * px.width + x) * 4 + 3]) }, c = a(96), rgb = Int(px.rgba[(160 * px.width + 96) * 4])
        // край: от плотного до пустого — не больше 2 клеток (8 точек)
        let edge = (96...191).first { a($0) < c / 10 } ?? 191, solid = (96...191).first { a($0) < c * 9 / 10 } ?? 96
        check(c >= 130 && c <= 150 && rgb * 100 / max(1, c) >= 70 && edge - solid <= 8, "занято: серое светлое \(c), цвет \(rgb), край \(edge - solid) точек")
    } else { check(false, "занято: картинка серого") }

    // п.20: притягивание — свободное место само, рядом с занятым — ближайшее свободное, всё занято — нет
    let free = Taken.nearest(x: 0.3, y: 0.5, width: wd, in: one, reach: wd)
    check(free.map { $0.x == 0.3 && $0.y == 0.5 } ?? false, "притягивание: свободное место не двигается")
    let near = Taken.nearest(x: 0.5 + wd * 0.3, y: 0.5, width: wd, in: one, reach: wd * Taken.pull)
    check(near.map { Taken.fits(x: $0.x, y: $0.y, width: wd, in: one) && hypot($0.x - (0.5 + wd * 0.3), ($0.y - 0.5) / TreeShape.sceneAspect) <= wd * Taken.pull + 1e-9 } ?? false,
          "притягивание: задела — встаёт рядом, не дальше \(Taken.pull) ширины")
    check(Taken.nearest(x: 0.5, y: 0.5, width: wd, in: FriendsMask(0..<FriendsMask.count), reach: wd) == nil, "притягивание: всё занято — не вешается")
    check(Taken.nearest(x: 0.5 + wd * 0.3, y: 0.5, width: wd, in: one, reach: wd, accept: { _, _ in false }) == nil, "притягивание: только туда, где можно по ветками и кнопкам")
    if let g = cat.entries(.garland, tree: "modern").first {
        let b = FriendsCells.band(g), base = LinePath.pack([LinePoint(x: 0.3, y: 1.0), LinePoint(x: 0.7, y: 1.0)])
        let m = Taken.lines([Strand(kind: .garland, art: g.id, path: base)], band: { _ in b })
        let close = LinePath.pack([LinePoint(x: 0.3, y: 1.0 + b.thick * 0.3), LinePoint(x: 0.7, y: 1.0 + b.thick * 0.3)])
        let moved = Taken.nudge(path: close, band: b, in: m, reach: b.thick * Taken.linePull)
        check(!Taken.fits(path: close, band: b, in: m) && moved.map { Taken.fits(path: $0, band: b, in: m) } ?? false, "притягивание: гирлянда рядом с гирляндой чуть сдвигается и ложится")
        let shift = moved.map { hypot(Double($0[0] - close[0]), Double($0[1] - close[1])) / LinePath.unit } ?? 1
        check(shift <= b.thick * Taken.linePull + 0.001, "притягивание: сдвиг небольшой \(String(format: "%.3f", shift))")
        check(Taken.nudge(path: base, band: b, in: m, reach: b.thick * 0.25) == nil, "притягивание: прямо поверх гирлянды и далеко от свободного — не ложится")
    }

    // р8 (владелец 23.12): мишура и гирлянды — волнами по карте веток, вертикальная мишура — тремя ярусами, без стирания пятнами
    for t in cat.trees {
        let s = t.shape
        guard let m = s.branches else { check(false, "\(t.id): нет карты веток (tools/branch_map.py)"); continue }
        check(m.cols == m.valleys.count && m.tiers >= 6 && m.spacing > 0.03 && m.spacing < 0.12 && m.tips > 20, "\(t.id): карта веток — ярусов \(m.tiers), шаг \(m.spacing), кончиков \(m.tips)")
        // ровная линия поперёк ёлки ложится мягкой волной: есть изгибы, но небольшие; те же точки — та же волна
        let y = s.sceneY(0.55) / TreeShape.sceneAspect, half = s.half(at: 0.55)
        let flat = LinePath.pack([LinePoint(x: s.cx - half * 0.8, y: y), LinePoint(x: s.cx + half * 0.8, y: y)])
        for kind in [DecorKind.tinsel, .garland] {
            let w = StrandForm.shapes(flat, kind: kind, shape: s), again = StrandForm.shapes(flat, kind: kind, shape: s)
            let ys = w.first?.map(\.y) ?? [], lo = ys.min() ?? y, hi = ys.max() ?? y
            var turns = 0
            if ys.count > 2 { for i in 1..<(ys.count - 1) where (ys[i] - ys[i - 1]) * (ys[i + 1] - ys[i]) < 0 { turns += 1 } }
            check(w.count == 1 && w == again && hi - lo > 0.004 && hi - lo < 0.06 && turns >= 4 && abs((lo + hi) / 2 - y) < 0.03,
                  "\(t.id) \(kind): прямая линия — волной по веткам (размах \(String(format: "%.3f", hi - lo)), изгибов \(turns)), каждый раз одинаково")
        }
        // вертикальная мишура — три волны поперёк ёлки на разных ярусах в пределах линии; гирлянда может висеть вертикально
        let top = s.sceneY(0.35) / TreeShape.sceneAspect, low = s.sceneY(0.8) / TreeShape.sceneAspect
        let down = LinePath.pack([LinePoint(x: s.cx + 0.02, y: top), LinePoint(x: s.cx - 0.01, y: (top + low) / 2), LinePoint(x: s.cx + 0.03, y: low)])
        let tiers = StrandForm.parts(down, kind: .tinsel, shape: s), ty = tiers.map { $0[0].y }
        let count = s.zones.isEmpty ? tiers.count == StrandForm.tiers : tiers.count >= 2
        let least: Double = s.zones.isEmpty ? 0.1 : 0.03
        let level = tiers.allSatisfy { (p: [LinePoint]) -> Bool in p.allSatisfy { $0.y == p[0].y } && p[p.count - 1].x - p[0].x >= least }
        let apart = zip(ty, ty.dropFirst()).allSatisfy { (a: Double, b: Double) -> Bool in b - a > 0.03 || abs(b - a) < 1e-9 }
        let within = ty.allSatisfy { (y: Double) -> Bool in y >= top - 0.05 && y <= low + 0.05 }
        let clear = tiers.allSatisfy { (p: [LinePoint]) -> Bool in p.allSatisfy { !s.blocked($0, pad: 0, s.zones) } }
        check(count && level && apart && within && clear, "\(t.id): вертикальная мишура — \(tiers.count) куска на ярусах поперёк ёлки, мимо шаров и банта \(ty.map { String(format: "%.3f", $0) })")
        check(StrandForm.parts(down, kind: .garland, shape: s).count == 1 && StrandForm.parts(flat, kind: .tinsel, shape: s).count == 1, "\(t.id): гирлянда вертикально и мишура поперёк — как провели")
        // место занимает то, что лежит на ёлке: ярусы, а не вертикальная полоса
        if let tin = cat.entries(.tinsel, tree: t.id).first {
            let b = FriendsCells.band(tin), cells = Set(Taken.cells(down, kind: .tinsel, band: b, shape: s)), raw = Set(FriendsCells.line(down, thick: b.thick))
            let rows = Set(cells.map { $0 / FriendsRules.gridW }).count, wide = Set(cells.map { $0 % FriendsRules.gridW }).count
            check(!cells.isEmpty && cells != raw && wide > Set(raw.map { $0 % FriendsRules.gridW }).count && rows < Set(raw.map { $0 / FriendsRules.gridW }).count,
                  "\(t.id): занято ярусами мишуры (\(rows) рядов, \(wide) столбиков), а не вертикальной полосой")
        }
    }
    // р8 (владелец 24.12): веточки ёлки поверх мишуры — вырезаны чётким контуром (tools/branch_map.py), каждая заходит на мишуру с края,
    // по одной вдоль линии: закрыта примерно пятая-треть длины, не вуаль; одинаково при каждом расчёте
    for t in cat.trees {
        let s = t.shape, twigs = TwigPick.twigs(s)
        guard let sheet = s.branches?.sheet, sheet.count == 4, twigs.count >= 100 else { check(false, "\(t.id): нет веточек ёлки (tools/branch_map.py)"); continue }
        let inside = twigs.allSatisfy { $0.x1 > $0.x0 && $0.y1 > $0.y0 && $0.sx >= 0 && $0.sy >= 0 && $0.sx + $0.sw <= sheet[0] && $0.sy + $0.sh <= sheet[1] }
        check(inside, "\(t.id): веточки лежат в своём листе")
        guard let tin = cat.entries(.tinsel, tree: t.id).first(where: { ($0.tile?[1] ?? 0) > 80 }), let tile = tin.tile else { continue }
        let half = tile[1] * StrandSpec.tinselScale * StrandSpec.tinselHalf
        var shares: [Double] = [], edge = true, apart = true, same = true
        for f in stride(from: 0.3, through: 0.86, by: 0.08) {
            let y = s.sceneY(f) / TreeShape.sceneAspect, w = s.half(at: f) * 0.75
            let path = LinePath.pack([LinePoint(x: s.cx - w, y: y), LinePoint(x: s.cx + w, y: y)])
            guard let walk = StrandForm.walks(path, kind: .tinsel, shape: s).first else { continue }
            let got = TwigPick.pick(walk, half: half, twigs: twigs)
            same = same && got == TwigPick.pick(walk, half: half, twigs: twigs)
            // вдоль линии (почти ровной): сколько длины под веточками; веточка выходит за край полосы
            var spans: [(Double, Double)] = []
            for k in got {
                // середина полосы у веточки: ближайшая к её середине точка линии (волна чуть наклонна — запас полутолщины)
                // поперёк линии в этом месте (волна бывает наклонной): рамка веточки выходит за видимый край фольги и заходит на полосу
                let b = twigs[k], c = LinePoint(x: (b.x0 + b.x1) / 2, y: (b.y0 + b.y1) / 2), pts = walk.points
                let j = pts.indices.min { pts[$0].distance(c) < pts[$1].distance(c) } ?? 0, m = pts[j]
                let a = pts[max(0, j - 1)], z = pts[min(pts.count - 1, j + 1)], ang = atan2(z.y - a.y, z.x - a.x)
                let ns = [(b.x0, b.y0), (b.x1, b.y0), (b.x0, b.y1), (b.x1, b.y1)].map { -sin(ang) * ($0.0 - m.x) + cos(ang) * ($0.1 - m.y) }
                let n0 = ns.min() ?? 0, n1 = ns.max() ?? 0
                edge = edge && (n0 < -half * TwigPick.poke * 0.99 || n1 > half * TwigPick.poke * 0.99) && n1 > -half && n0 < half
                spans.append((b.x0, b.x1))
            }
            apart = apart && zip(spans, spans.dropFirst()).allSatisfy { $0.0.1 <= $0.1.0 + 1e-9 }
            shares.append(spans.reduce(0) { $0 + $1.1 - $1.0 } / max(1e-9, w * 2))
        }
        let share = shares.reduce(0, +) / Double(max(1, shares.count))
        check(edge && apart && same && share >= 0.12 && share <= 0.4,
              "\(t.id): веточки поверх мишуры — с края \(edge), по одной \(apart), каждый раз те же \(same); под веточками \(Int(share * 100))% длины \(shares.map { Int($0 * 100) })")
    }
    // р8 (проверяющий): самая длинная и толстая линия волной и ярусами — клеток не больше, чем примет сервер «С друзьями» (MAX_CELLS 600),
    // точек пути — не больше MAX_PATH (200 чисел); иначе у друзей линия не повесится
    for t in cat.trees {
        let s = t.shape
        for kind in [DecorKind.tinsel, .garland] {
            let thick = cat.entries(kind, tree: t.id).map(FriendsCells.band).max { $0.thick < $1.thick }
            guard let b = thick else { continue }
            var most = 0, longest = 0
            // зигзаг поперёк ёлки сверху вниз и вертикальный зигзаг — оба длиной до предела линии
            let across = (0..<40).map { i -> LinePoint in
                let f = 0.2 + 0.7 * Double(i) / 39, half = s.half(at: f) * 0.9
                return LinePoint(x: s.cx + (i % 2 == 0 ? -half : half), y: s.sceneY(f) / TreeShape.sceneAspect)
            }
            let down = (0..<40).map { i in LinePoint(x: s.cx + (i % 2 == 0 ? -0.02 : 0.02), y: s.sceneY(0.15 + 0.8 * Double(i) / 39) / TreeShape.sceneAspect) }
            for raw in [across, down] {
                let path = LinePath.finished(raw, limit: StrandSpec.limit(kind))
                longest = max(longest, path.count)
                most = max(most, Taken.cells(path, kind: kind, band: b, shape: s).count)
            }
            check(most > 0 && most <= 600 && longest <= 200, "\(t.id) \(kind): самая длинная линия — клеток \(most) (сервер до 600), чисел пути \(longest) (до 200)")
        }
    }
    // никаких стёртых пятен и тени под мишурой (серые полоски сборки 52): нырков нет, мишура рисуется целиком
    do {
        let app = URL(fileURLWithPath: CommandLine.arguments[1]).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("App")
        let art = (try? String(contentsOf: app.appendingPathComponent("Scene/StrandArt.swift"), encoding: .utf8)) ?? ""
        let gone = !FileManager.default.fileExists(atPath: app.appendingPathComponent("Core/StrandTuck.swift").path)
        check(!art.isEmpty && gone && !art.contains("destinationOut") && !art.contains("setShadow") && !art.contains("StrandTuck") && !art.contains("hide("),
              "мишура и провод не стираются пятнами и без серой тени")
        var users: [String] = []
        for f in (FileManager.default.enumerator(atPath: app.path)?.allObjects as? [String]) ?? [] where f.hasSuffix(".swift") {
            let src = (try? String(contentsOf: app.appendingPathComponent(f), encoding: .utf8)) ?? ""
            if src.contains("StrandArt.route(") || src.contains("StrandTuck") { users.append(f) }
        }
        check(users.isEmpty, "линии везде рисуются по карте веток (StrandForm), не по точкам пальца: \(users)")
        // владелец 24.12: мишура плотная и насыщенная — без белых звёздочек-искр, цветных отливов и осветления (она от них «прозрачная»)
        let tape = (try? String(contentsOf: app.appendingPathComponent("Scene/TapeStore.swift"), encoding: .utf8)) ?? ""
        let spec = (try? String(contentsOf: app.appendingPathComponent("Core/StrandSpec.swift"), encoding: .utf8)) ?? ""
        let sparkle = FileManager.default.fileExists(atPath: app.appendingPathComponent("Scene/Sparkle.swift").path)
        let tinsel = art.components(separatedBy: "static func tinsel(").dropFirst().first?.components(separatedBy: "/// что рисовать у гирлянды").first ?? ""
        check(!sparkle && !tinsel.isEmpty && !art.contains("Sparkle") && !tape.contains("shine") && !spec.contains("glint") && !spec.contains("shine")
              && !tinsel.contains("plusLighter") && !tinsel.contains("setAlpha(0") && !tinsel.contains("sourceAtop"),
              "мишура без искр-звёздочек, отливов и осветления: только своя фольга, плотная")
        // владелец 24.12: мишура сплошная; веточка ёлки местами поверх чётким контуром — отдельными веточками с края (TwigPick), не вуалью и не обрывками
        check(!tinsel.contains("core(") && !spec.contains("tinselCore") && tinsel.contains("cover.draw(over: walk") && art.contains("TwigPick.pick("),
              "веточки поверх мишуры — целыми веточками с края линии (TwigPick), а не полупрозрачным слоем на всю полосу")
        // владелец 24.12: края фольги плотные — дымка по краю картинки не рисуется, пряди целиком плотные, середина как есть
        let edge = (0...255).map(StrandSpec.solidEdge)
        check(edge[0] == 0 && edge[30] == 0 && edge[170] == 255 && edge[255] == 255 && zip(edge, edge.dropFirst()).allSatisfy { $0 <= $1 },
              "края мишуры плотные: дымка убрана, переход узкий \(edge[30]) \(edge[100]) \(edge[170])")
        check(tinsel.contains("solid: true") && tape.contains("func dense(") && tape.contains("solid ? dense("), "мишура везде (экран, снимок, «С друзьями», финал, ролик) рисуется плотной фольгой")
        // искр-звёздочек нет нигде: ни на мишуре, ни на гирляндах, ни на бусах — ни на экране, ни в снимке и ролике
        var stars: [String] = []
        for f in (FileManager.default.enumerator(atPath: app.path)?.allObjects as? [String]) ?? [] where f.hasSuffix(".swift") && (f.hasPrefix("Scene/") || f.hasPrefix("Friends/")) {
            let src = (try? String(contentsOf: app.appendingPathComponent(f), encoding: .utf8)) ?? ""
            if src.contains("Sparkle.") || src.contains("glint") { stars.append(f) }
        }
        check(stars.isEmpty, "белых звёздочек-искр на линиях нет нигде: \(stars)")
    }

    // п.22: «места нет» — пустая ёлка: есть; всё занято: нет; верхушка место находит всегда
    let fit = FriendsFit(shape: cat.shape("modern"), total: 110), toys = cat.entries(.toy, tree: "modern")
    if let toy = toys.first(where: { !$0.isTop }), let tin = cat.entries(.tinsel, tree: "modern").first {
        let all = FriendsMask(0..<FriendsMask.count), list = [(entry: toy, kind: DecorKind.toy), (entry: tin, kind: DecorKind.tinsel)]
        check(!fit.noRoom(list, toys: FriendsMask(), lines: FriendsMask()) && fit.noRoom(list, toys: all, lines: all), "конец: пустая ёлка — место есть, занятая — нет")
        check(!fit.noRoom(list, toys: all, lines: FriendsMask()) && !fit.noRoom(list, toys: FriendsMask(), lines: all), "конец: есть место хоть линии, хоть игрушке — играем")
        check(!fit.noRoom(list, toys: FriendsMask(), lines: all, reach: { _, _, _ in true }) && fit.noRoom(Array(list.prefix(1)), toys: FriendsMask(), lines: all, reach: { _, _, _ in false }),
              "конец: свободно только под кнопками (палец не достаёт) — места нет")
        if let top = toys.first(where: \.isTop) { check(!fit.noRoom(list + [(entry: top, kind: .toy)], toys: all, lines: all), "конец: верхушка в руке — место есть") }
    }

    // р10 (владелец 24.12 19:30): серое чужое место — ни игрушку, ни линию, ни одной клетки; по своему можно
    if let toy = toys.first(where: { !$0.isTop }), let tin = cat.entries(.tinsel, tree: "modern").first, let gar = cat.entries(.garland, tree: "modern").first {
        let shape = cat.shape("modern"), w = max(0.15, fit.width(toy)), tb = FriendsCells.band(tin), gb = FriendsCells.band(gar)
        let y = shape.sceneY(0.55) / TreeShape.sceneAspect, half = shape.half(at: 0.55)
        // мишура поперёк ёлки — та, что пришла серым с другого телефона (клетки там, где она легла на ветки)
        let across = LinePath.pack([LinePoint(x: shape.cx - half * 0.8, y: y), LinePoint(x: shape.cx + half * 0.8, y: y)])
        let tinCells = Taken.cells(across, kind: .tinsel, band: tb, shape: shape), tinMask = FriendsMask(tinCells)
        // игрушка краем на мишуре: по прежнему правилу (четверть) проходила
        let col = Int(shape.cx * Double(FriendsRules.gridW))
        func midRow(_ m: FriendsMask) -> Double {
            let rows = (0..<FriendsRules.gridH).filter { m[$0 * FriendsRules.gridW + col] }
            return (Double(rows.isEmpty ? 0 : rows[rows.count / 2]) + 0.5) / Double(FriendsRules.gridH)
        }
        let ty = midRow(tinMask)
        let edge = stride(from: 0.0, through: w * 0.6, by: 0.002).map { ty + $0 * TreeShape.sceneAspect }.first { yy in
            let c = FriendsCells.toy(x: shape.cx, y: yy, width: w), hit = tinMask.hits(c)
            return hit > 0 && hit * 4 <= c.count
        }
        check(edge != nil, "р10: есть место, где игрушка краем задевает мишуру меньше чем на четверть")
        if let yy = edge {
            check(Taken.fits(x: shape.cx, y: yy, width: w, in: FriendsMask()) && !Taken.fits(x: shape.cx, y: yy, width: w, in: FriendsMask(), hard: tinMask),
                  "р10: игрушка краем на ЧУЖУЮ мишуру — нельзя (серое), на свою — можно")
            let n = Taken.nearest(x: shape.cx, y: yy, width: w, in: FriendsMask(), hard: tinMask, reach: w * Taken.pull)
            check(n.map { tinMask.hits(FriendsCells.toy(x: $0.x, y: $0.y, width: w)) == 0 } ?? true, "р10: притягивание уводит игрушку с чужого серого целиком")
        }
        check(Taken.fits(x: shape.cx, y: ty, width: w, in: FriendsMask(), hard: FriendsMask()) && !Taken.fits(x: shape.cx, y: ty, width: w, in: FriendsMask(), hard: tinMask),
              "р10: игрушка прямо на мишуре: своя — можно, чужая — нельзя")
        // чужая игрушка посреди ёлки; гирлянда через неё: по прежнему правилу (треть) проходила — теперь нельзя; своя игрушка — можно
        let gAcross = LinePath.pack((0...24).map { LinePoint(x: shape.cx - half * 0.8 + half * 1.6 * Double($0) / 24, y: y) })
        let gCells = Taken.cells(gAcross, kind: .garland, band: gb, shape: shape)
        let ball = FriendsMask(FriendsCells.toy(x: shape.cx, y: midRow(FriendsMask(gCells)), width: w))
        check(ball.hits(gCells) > 0 && FriendsCells.fits(gCells, hangs: false, in: ball), "р10: гирлянда через игрушку задевает меньше трети (прежнее правило пускало)")
        check(Taken.fits(path: gAcross, band: gb, in: FriendsMask(), hard: FriendsMask(), kind: .garland, shape: shape)
              && !Taken.fits(path: gAcross, band: gb, in: FriendsMask(), hard: ball, kind: .garland, shape: shape),
              "р10: гирлянда по ЧУЖОЙ игрушке — нельзя, по своей — можно")
        check(!Taken.fits(path: gAcross, band: gb, in: tinMask, hard: tinMask, kind: .garland, shape: shape) || tinMask.hits(gCells) == 0,
              "р10: линия по чужой мишуре — нельзя")
        // линия, дошедшая до серого, кончается у его края: начало ложится и серого не задевает
        let cut = Taken.cut(path: gAcross, band: gb, in: FriendsMask(), hard: ball, least: 0.05, kind: .garland, shape: shape)
        check(cut.map { $0.count < gAcross.count && ball.hits(Taken.cells($0, kind: .garland, band: gb, shape: shape)) == 0 && LinePath.length(LinePath.unpack($0)) >= 0.05 } ?? false,
              "р10: линия кончается у края чужого серого")
        check(Taken.cut(path: gAcross, band: gb, in: FriendsMask(), hard: FriendsMask(), least: 0.05, kind: .garland, shape: shape) == gAcross, "р10: свободная линия не режется")
        // «места нет» видит то же правило: всё свободное — только чужое серое
        let rest = FriendsMask(0..<FriendsMask.count), list = [(entry: toy, kind: DecorKind.toy), (entry: tin, kind: DecorKind.tinsel)]
        check(!fit.noRoom(list, toys: FriendsMask(), lines: FriendsMask()) && fit.noRoom(list, toys: FriendsMask(), lines: FriendsMask(), hard: rest),
              "р10: конец — ёлка вся в чужом сером: места нет")
    }

    // р10: приложение и сервер считают одинаково: чужое — ни одной клетки, «места нет» — с той же доли
    if let rules = try? String(contentsOfFile: "server/friends/src/rules.js", encoding: .utf8), let tree = try? String(contentsOfFile: "server/friends/src/tree.js", encoding: .utf8) {
        check(rules.contains("export const FULL_SHARE = \(FriendsFit.fullShare);") && rules.contains("export const OTHER_OVERLAP = 0;")
              && rules.contains("export const TOY_OVERLAP = 1 / 4, LINE_OVERLAP = 1 / 3;") && tree.contains("overlap(other, q.cells) > OTHER_OVERLAP"),
              "р10: сервер и приложение — пороги одинаковые (четверть, треть, чужое 0, конец с \(FriendsFit.fullShare))")
    } else { check(false, "р10: правила сервера не прочитаны") }

    // р10: серое — чужое по маскам сервера (otherToys/otherLines), а не «общая минус моё»: чужая мишура под моей мишурой не пропадает; верхушка — без серого
    do {
        let me = FriendsMember(no: 1, emblem: "lx_s01", done: false)
        let mineLine = FriendsPlacement(uid: "m1", kind: .tinsel, art: "tin_01", path: [0, 0, 100, 0], cells: [100, 101, 102])
        let top = FriendsPlacement(uid: "t2", kind: .toy, art: "top_01", top: true, x: 0.5, y: 0.1, width: 0.2, cells: [20, 21])
        let otherLine = FriendsMask([101, 102, 103]), otherToy = FriendsMask([500])
        var st = FriendsState(id: "t", code: "12356", tree: "modern", phase: .decorating, now: 0, lobbyEnds: 0, endsAt: nil, finishedAt: nil, owner: false, me: me, members: [me],
                              hand: [], placements: [mineLine, top], toys: FriendsMask([20, 21, 500]).base64, lines: FriendsMask([100, 101, 102, 103]).base64, hung: 3, total: 10, rev: 1)
        let old = FriendsScene.zones(st, mine: FriendsScene.mine(st, outbox: []))
        check(!old.others.lines[101] && old.others.lines[103] && !old.others.toys[20] && old.others.toys[500], "р10: сервер до р10 — чужое разностью, верхушка без серого")
        st.otherToys = FriendsMask([20, 21, 500]).base64; st.otherLines = otherLine.base64
        let z = FriendsScene.zones(st, mine: FriendsScene.mine(st, outbox: []))
        check(z.others.lines == otherLine && z.others.toys == otherToy, "р10: чужое по маскам сервера: чужая мишура под моей видна серым, чужой верхушки в сером нет")
        let hard = z.others.toys.union(z.others.lines)
        check(!FriendsCells.fits([101, 900, 901, 902, 903, 904, 905, 906], hangs: true, in: z.toys, hard: hard) && FriendsCells.fits([100, 900, 901, 902], hangs: true, in: z.toys, hard: hard),
              "р10: игрушка на клетку чужой мишуры (под моей) — нельзя, на свою мишуру — можно")
    }

    // п.20, п.22: сколько реально помещается на каждой ёлке (без раскладки экрана). «С друзьями»: размеры как при 110,
    // 13 % гирлянд и 8 % мишуры; одиночный: игрушки по середине ползунка, линии по 0,6 ширины сцены. Числа — в отчёт
    for t in cat.trees {
        let f = FriendsFit(shape: t.shape, total: 110)
        let ts = cat.entries(.toy, tree: t.id).filter { !$0.isTop }, gs = cat.entries(.garland, tree: t.id), ns = cat.entries(.tinsel, tree: t.id)
        guard !ts.isEmpty, !gs.isEmpty, !ns.isEmpty else { continue }
        func fill(toyWidth: (Catalog.Entry) -> Double, lineLimit: (Catalog.Entry, DecorKind) -> Double) -> (toys: Int, lines: Int) {
            var tm = FriendsMask(), lm = FriendsMask(), nt = 0, nl = 0, toyOut = false, lineOut = false, i = 0
            while !(toyOut && lineOut), i < 600 {
                // из 100: 13 гирлянд, 8 мишур, остальное игрушки
                let r = i % 100, g = (r + 1) * 13 / 100 > r * 13 / 100, n = (r + 1) * 8 / 100 > r * 8 / 100
                let k: DecorKind = g ? .garland : n ? .tinsel : .toy
                i += 1
                if k == .toy || lineOut {
                    guard !toyOut else { continue }
                    let e = ts[nt % ts.count], w = toyWidth(e)
                    guard let p = f.freeToy(width: w, in: tm, step: w * 0.25) else { toyOut = true; continue }
                    tm.insert(FriendsCells.toy(x: p.x, y: p.y, width: w)); nt += 1
                } else {
                    let e = k == .garland ? gs[nl % gs.count] : ns[nl % ns.count], b = FriendsCells.band(e)
                    guard let path = f.freeLine(e, limit: lineLimit(e, k), in: lm) else { lineOut = true; continue }
                    lm.insert(FriendsCells.line(path, thick: b.thick, drop: b.drop)); nl += 1
                }
            }
            return (nt, nl)
        }
        let friends = fill(toyWidth: { f.width($0) }, lineLimit: { f.limit($0, kind: $1) })
        let solo = fill(toyWidth: { ($0.width ?? 0.15) * DecorScale.factor(0.5) }, lineLimit: { min(0.6, StrandSpec.limit($1)) })
        print("вместимость", t.id, "«С друзьями»:", friends.toys + friends.lines, "(игрушек \(friends.toys), линий \(friends.lines))",
              "одиночный:", solo.toys + solo.lines, "(игрушек \(solo.toys), линий \(solo.lines))")
        check(friends.toys + friends.lines >= 100, "\(t.id): «С друзьями» помещается \(friends.toys + friends.lines) — 110 почти целиком")
    }
}
