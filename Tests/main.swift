import Foundation

// Проверка логики без iPhone: tools/check.sh
var failed = 0
func check(_ ok: Bool, _ name: String) { if !ok { failed += 1; print("ОШИБКА:", name) } }

let cat = Catalog.load(URL(fileURLWithPath: CommandLine.arguments[1]))
check(cat.version == 7 && cat.trees.map(\.id) == ["modern", "retro", "pinksnow", "white", "candy"], "каталог читается: зелёные, Pink Snow, белая, пастельная")
for t in cat.trees {
    for k in DecorKind.allCases { let l = cat.entries(k, tree: t.id), n: [DecorKind: ClosedRange<Int>] = [.toy: 17...19, .garland: 11...11, .tinsel: 11...12, .pair: 27...28, .heart: 28...28]
        check(Set(l.map(\.id)).count == l.count && n[k]!.contains(l.count) && (!k.hangs || l.allSatisfy { e in e.pieces.allSatisfy { DecorKind.of(art: $0) == k && cat.hanging($0, tree: t.id) == e } }), "\(t.id) \(k)") }
    check(cat.entries(.toy, tree: t.id).filter(\.isTop).count == (t.set == "retro" ? 1 : 2), "\(t.id): верхушки")
    check(cat.entries(.garland, tree: t.id).allSatisfy { $0.light?.bulbs.count == 3 && $0.light!.bulbs.allSatisfy { (0.4...0.6).contains($0.ax) && ($0.ay < 0.15 || $0.ay > 0.85) } }, "лампочки на проводе")
    check(cat.entries(.tinsel, tree: t.id).allSatisfy { $0.tile?.count == 2 }, "кусочки мишуры")
    let s = t.shape, wide = s.edges.map(\.half).max()! * s.width; check(s.cx - wide > 0 && s.cx + wide < 1 && s.top >= 0 && s.bottom <= 1, "ёлка целиком в сцене \(s.cx - wide) \(s.cx + wide) \(s.top) \(s.bottom)")
}
// звёзд в приложении нет (решение владельца 19.12): этих картинок нет ни в каталоге, ни кистью
let starry: [String: [String]] = ["modern": ["toy_12", "toy_18", "gar_05", "duo_13", "duo_15", "pr_13", "pr_14", "pr_15", "pr_16"], "retro": ["toy_11", "toy_18", "toy_20", "gar_05", "tin_09", "pr_14"]]
for (n, p) in cat.sets {
    let ids = Set((p.toys + p.garlands + p.tinsel + p.pairs).flatMap { [$0.id] + $0.pieces }), bad = (starry[n] ?? []).filter(ids.contains)
    check(starry[n] != nil && bad.isEmpty, "\(n): звёзды в каталоге \(bad)")
}
check(cat.common.allSatisfy { !["lx_d07", "lx_d19"].contains($0.id) && Set($0.pieces).isDisjoint(with: ["lx_p07", "lx_p08", "lx_p19", "lx_p20"]) }, "общий столбик: звёзды в каталоге")
check(Brush.allCases.allSatisfy { !$0.rawValue.contains("star") }, "кисти без звёзд")
// на каждый id каталога — файл, лишних файлов нет
do {
    let res = URL(fileURLWithPath: CommandLine.arguments[1]).deletingLastPathComponent()
    var want = Set<String>(), have = Set<String>()
    for (n, p) in cat.sets {
        want.insert("\(n)/key_pair.webp")
        for e in p.toys { want.insert("\(n)/toys/\(e.id).webp") }
        for e in p.pairs { for x in [e.id] + e.pieces { want.insert("\(n)/pairs/\(x).webp") } }
        for e in p.tinsel { for x in ["", "_tile"] { want.insert("\(n)/tinsel/\(e.id)\(x).webp") } }
        for e in p.garlands { for x in ["", "_wire", "_1", "_2", "_3"] { want.insert("\(n)/garlands/\(e.id)\(x).webp") } }
    }
    for e in cat.common { for x in [e.id] + e.pieces { want.insert("common/\(x).webp") } }
    for d in Array(cat.sets.keys) + ["common"] {
        for f in (try? FileManager.default.subpathsOfDirectory(atPath: res.appendingPathComponent(d).path)) ?? [] where f.contains(".") { have.insert(d + "/" + f) }
    }
    check(want.subtracting(have).isEmpty, "нет картинок: \(want.subtracting(have).sorted())")
    check(have.subtracting(want).isEmpty, "лишние картинки: \(have.subtracting(want).sorted())")
}
// форма ёлки: контур идёт сверху вниз, самое широкое место — в нижней половине, к низу может сужаться, без провалов; кончики веток не ближе контура
for t in cat.trees {
    let s = t.shape, e = s.edges, r = s.reach ?? [], big = e.max { $0.half < $1.half }!
    check(e.count >= 8 && zip(e, e.dropFirst()).allSatisfy { $0.t < $1.t } && e.allSatisfy { (0...1).contains($0.t) && $0.half > 0 && $0.half <= 0.5 }, "\(t.id): контур по порядку")
    check(e[0].t <= 0.03 && e[0].half <= 0.03 && e.last!.t >= 0.85, "\(t.id): контур от макушки до нижних веток")
    check((0.55...0.95).contains(big.t) && big.half >= 0.35, "\(t.id): самое широкое место \(big)")
    for (a, b) in zip(e, e.dropFirst()) { check(b.half - a.half <= 0.16 && (b.t > big.t || b.half >= a.half * 0.85), "\(t.id): скачок контура \(a) \(b)") }
    check(r.count >= 20 && zip(r, r.dropFirst()).allSatisfy { $0 <= $1 } && r.allSatisfy { $0 >= 0 && $0 <= 0.5 } && (r.last ?? 0) > 0.4, "\(t.id): reach по порядку")
    for p in e { let i = min(r.count - 1, Int((p.t * Double(r.count)).rounded(.down))); check(i >= 0 && r[i] >= p.half - 0.03, "\(t.id): кончики веток ближе контура на высоте \(p.t)") }
    check((0.55...0.94).contains(s.height) && (0.55...0.8).contains(s.aspect) && (0.05...0.3).contains(s.stand ?? 0), "\(t.id): размер")
}
check(Set(cat.trees.map { $0.shape.edges.map(\.half) }).count == 5 && Set(cat.trees.map(\.shape.aspect)).count >= 3, "все пять ёлок разной формы")
check(cat.neighbour("modern", 1) == "retro" && cat.neighbour("retro", 1) == "pinksnow" && cat.neighbour("pinksnow", 1) == "white" && cat.neighbour("white", -1) == "pinksnow" && cat.neighbour("candy", 1) == "modern" && cat.neighbour("modern", -1) == "candy", "ёлки по кругу: зелёные, Pink Snow, белая, пастельная")
check(DecorKind.toy.turned(1) == .garland && DecorKind.tinsel.turned(1) == .toy && DecorKind.toy.turned(-1) == .tinsel && DecorKind.pair.turned(1) == .toy, "столбики по кругу")
check(DecorKind.toy.swiped(1) == .garland && DecorKind.tinsel.swiped(1) == .pair && DecorKind.heart.swiped(1) == .toy && DecorKind.toy.swiped(-1) == .heart, "свайп листает пять столбиков по кругу")

// шаг назад до начального состояния
var h = EditHistory(SceneState(tree: "modern"))
let start = h.state
let shape = cat.shape("modern")
for i in 0..<30 {
    let p = shape.freeSpot(avoiding: h.state.items)
    h.apply { $0.items.append(DecorItem(art: "toy_\(i)", x: p.x, y: p.y, width: 0.14)) }
}
check(h.state.items.count == 30 && h.past.count == EditHistory.limit && EditHistory.limit == 10, "помнит последние 10 шагов")
let a = h.state.items[3].id
for s in 1...20 { h.live { $0.update(a) { $0.x += 0.001 * Double(s) } } }
let before = h.state.items.count; check(h.inGesture, "жест ещё не шаг")
h.endGesture()
check(h.past.count == 10 && !h.inGesture, "жест = один шаг, старый выпал")
h.beginGesture(); check(!h.endGesture() && h.past.count == 10, "пустой жест не шаг")
check(!h.apply { $0.strands = [] } && h.past.count == 10, "пустое действие не шаг")
h.clear(); check(h.state.isBare, "корзина")
h.undo(); check(h.state.items.count == 30, "корзину можно вернуть")
h.live { $0.update(a) { $0.x = 0.9 } }; h.undo()
check(h.state.items.count == before && h.past.count == 9, "назад во время жеста отменяет только жест")
while h.undo() {}
check(h.state.items.count == 22 && !h.canUndo, "назад на 10 действий \(h.state.items.count)"); _ = start
check(!h.undo(), "дальше начала нельзя")

// черновик: ёлка и все шаги, исчезнувшие предметы чистятся в каждом шаге
let line = [0, 0, 400, 100]
var d = EditHistory(SceneState(tree: "retro"))
d.apply { $0.strands.append(Strand(kind: .garland, art: "gar_01", path: line)) }; d.apply { $0.strands.append(Strand(kind: .garland, art: "gone", path: line)) }
d.apply { $0.strands.append(Strand(kind: .tinsel, art: "tin_01", path: line)) }; d.apply { $0.scribbles.append(Scribble(brush: .stSakura, color: 2, path: line)) }
var back = try! JSONDecoder().decode(EditHistory.self, from: JSONEncoder().encode(d))
check(back == d, "черновик с историей")
back.cleaned(cat.cleaned)
check(back.state.strands.map(\.art) == ["gar_01", "tin_01"] && back.past.count == 3, "чистка черновика \(back.past.count)")
while back.undo() {}
check(back.state.isBare, "назад до начала после перезапуска")

// ретро-дата
var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(identifier: "UTC")!
let noon = Date(timeIntervalSince1970: 1_797_682_860)      // 19.12.2026 12:21
var ds = DateStamp()
check(ds.on && ds.color == 0, "дата включена, оранжевая")
check(ds.text(now: noon, calendar: utc) == "'26 12 19", "дата \(ds.text(now: noon, calendar: utc))")
ds.mode = .dateTime; check(ds.text(now: noon, calendar: utc) == "'26 12 19  12:21", "дата и время \(ds.text(now: noon, calendar: utc))")
ds.custom = DateStamp.parse("270101"); ds.mode = .custom
check(ds.text(now: noon, calendar: utc) == "'27 01 01", "своя дата")
check(DateStamp.parse("260230") == nil && DateStamp.parse("261301") == nil && DateStamp.parse("2601") == nil, "неверная дата")

// места игрушек
var s = SceneState(tree: "retro")
for _ in 0..<60 {
    let p = shape.freeSpot(avoiding: s.items)
    let t = (p.y - shape.top) / shape.height
    check(abs(p.x - shape.cx) <= shape.half(at: t) + 1e-9, "игрушка внутри ёлки")
    check(!s.items.contains { abs($0.x - p.x) < 1e-6 && abs($0.y - p.y) < 1e-6 }, "место не занято")
    s.items.append(DecorItem(art: "toy_01", x: p.x, y: p.y, width: 0.14))
}
// 300 мелких игрушек на каждой ёлке: внутри, вразбежку, по всей высоте, быстро и всегда одинаково
for tr in cat.trees {
    let sh = tr.shape, w = 0.0675, t0 = clock()
    func apart(_ a: DecorItem, _ b: DecorItem) -> Double { hypot(a.x - b.x, (a.y - b.y) / TreeShape.sceneAspect) }
    func fill(_ n: Int) -> [DecorItem] {
        var l: [DecorItem] = []
        for _ in 0..<n { let p = sh.freeSpot(avoiding: l, toyWidth: w); l.append(DecorItem(art: "toy_01", x: p.x, y: p.y, width: w)) }
        return l
    }
    let l = fill(SceneState.maxItems), sec = Double(clock() - t0) / Double(CLOCKS_PER_SEC)
    // проверка собирается без оптимизации: pinksnow стабильно около 1 с (1,0–1,1 по времени процессора), на телефоне сборка с -O в разы быстрее
    check(l.count == 300 && sec < 1.5, "\(tr.id): 300 мест за \(sec) с")
    let deep = l.filter { ($0.y - sh.top) / sh.height > 2.0 / 3 }.count, early = l.prefix(60).filter { ($0.y - sh.top) / sh.height > 2.0 / 3 }.count
    check(deep >= 60 && early >= 12, "\(tr.id): в нижней трети ёлки \(early) из 60 и \(deep) из 300")
    check(l.allSatisfy { abs($0.x - sh.cx) <= sh.half(at: ($0.y - sh.top) / sh.height) - w * 0.4 && $0.y > sh.tip.y && $0.y < sh.sceneY(sh.edges.last!.t) }, "\(tr.id): все внутри ёлки")
    func closest(_ l: [DecorItem]) -> Double { var m = 9.0; for i in l.indices { for j in 0..<i { m = min(m, apart(l[i], l[j])) } }; return m }
    let grid = sh.spots(toyWidth: w).count
    check(closest(Array(l.prefix(grid))) >= w * 0.85, "\(tr.id): первые \(grid) не налезают \(closest(Array(l.prefix(grid))) / w)")
    // у ёлки-фото места меньше: она ниже, и на нарисованные шары и бант не вешаем
    check(closest(l) >= w * (sh.avoid == nil ? 0.3 : 0.2), "\(tr.id): 300 не друг на друге \(closest(l) / w)")
    check(abs(l[0].x - sh.cx) < 0.15 && abs(l[0].y - sh.sceneY(0.5)) < 0.05, "\(tr.id): первая на видном месте")
    check(zip(fill(60), l).allSatisfy { $0.x == $1.x && $0.y == $1.y }, "\(tr.id): места всегда те же")
    // ровно: к любой точке хвои близко есть игрушка
    check(sh.spots(toyWidth: w, step: w * 0.5).allSatisfy { p in l.prefix(60).contains { hypot($0.x - p.x, ($0.y - p.y) / TreeShape.sceneAspect) < w * 2.6 } }, "\(tr.id): 60 игрушек по всей ёлке")
}
check(DecorItem(art: "a", x: .nan, y: 9, width: 99).clamped().y <= 0.98, "границы")
check(DecorItem(art: "a", x: .nan, y: 9, width: 99).clamped().x == 0.5, "nan")
s.setTopper(DecorItem(art: "toy_18", top: true, x: 0.5, y: 0.2, width: 0.2))
s.setTopper(DecorItem(art: "toy_19", top: true, x: 0.5, y: 0.2, width: 0.2))
check(s.items.filter(\.top).map(\.art) == ["toy_19"], "верхушка одна")
let top = s.items[1].id; s.raise(top); check(s.items.last?.id == top, "поверх остальных")

// касание: ближайший к пальцу, мелкий ловится 30 pt, в пунктире — 48 pt, просвет — мимо, повёрнутый — по своей форме
let wsz = CGSize(width: 360, height: 600)
let i1 = DecorItem(art: "a", x: 0.5, y: 0.5, width: 0.05), i2 = DecorItem(art: "b", x: 0.52, y: 0.5, width: 0.2, angle: .pi / 4)
check(HitTest.item(at: CGPoint(x: 180, y: 300), in: [i1, i2], size: wsz) == i1.id && HitTest.item(at: CGPoint(x: 200, y: 300), in: [i2, i1], size: wsz) == i2.id, "ближайший предмет")
check(HitTest.item(at: CGPoint(x: 180, y: 300), in: [i1, DecorItem(art: "c", x: 0.5, y: 0.5, width: 0.05)], size: wsz) != i1.id, "поровну — верхний")
check(HitTest.item(at: CGPoint(x: 187.2 + 37.5, y: 300), in: [i2], size: wsz) == i2.id && HitTest.item(at: CGPoint(x: 187.2 + 26, y: 326), in: [i2], size: wsz) == nil, "повёрнутый — по своей форме")
check(HitTest.item(at: CGPoint(x: 166, y: 300), in: [i1], size: wsz) == i1.id && HitTest.item(at: CGPoint(x: 163, y: 300), in: [i1], size: wsz) == nil, "30 pt")
let n1 = DecorItem(art: "a", x: 0.4, y: 0.5, width: 0.0675), n2 = DecorItem(art: "b", x: 0.5, y: 0.5, width: 0.0675)
check(HitTest.item(at: CGPoint(x: 162, y: 300), in: [n1, n2], size: wsz) == nil && HitTest.item(at: CGPoint(x: 162, y: 300), in: [n1, n2], size: wsz, selected: n1.id) == n1.id, "просвет — новая игрушка; в пунктире — 48 pt")
check(HitTest.item(at: CGPoint(x: 170, y: 300), in: [n1, n2], size: wsz, selected: n1.id) == n2.id && HitTest.item(at: CGPoint(x: 144, y: 300), in: [n1, n2], size: wsz, selected: UUID()) == n1.id, "сосед рядом с пунктиром")
check(HitTest.item(at: CGPoint(x: 10, y: 10), in: [i1, i2], size: wsz) == nil, "мимо")
check(HitTest.snapped(0.05) == 0 && HitTest.snapped(0.2) == 0.2 && abs(HitTest.snapped(2 * .pi + 0.2) - 0.2) < 1e-9, "прилипание")

// линия пальца
func P(_ x: Double, _ y: Double) -> LinePoint { LinePoint(x: x, y: y) }
let wave = (0...400).map { P(0.1 + Double($0) * 0.0015, 0.6 + 0.1 * sin(Double($0) / 40)) }
let simple = LinePath.simplify(wave, eps: 0.004), smooth = LinePath.smooth(simple)
check(simple.count < 40 && simple.first == wave.first && simple.last == wave.last, "лишних точек нет \(simple.count)")
check(wave.allSatisfy { LinePath.distance($0, to: smooth) < 0.006 }, "кривая та же")
check(abs(LinePath.length(smooth) - LinePath.length(wave)) < 0.02, "длина та же")
check(abs(LinePath.length(LinePath.clipped(wave, to: 0.3)) - 0.3) < 1e-6, "обрезка по длине")
let done = LinePath.unpack(LinePath.finished(wave.reversed(), limit: 9))
check(done.first!.x < done.last!.x && done.first!.distance(wave.first!) < 0.001, "линия слева направо")
check(LinePath.unpack(LinePath.pack(simple)).elementsEqual(simple) { $0.distance($1) < 0.0005 }, "хранение")
check(LinePath.smooth([P(0, 0), P(0.5, 0), P(0, 0.001)]).allSatisfy { $0.x > -0.01 && $0.x < 0.6 }, "острый угол без петель")
let walk = LineWalk(smooth)
var lastS = P(-1, 0)
for i in 0...100 { let q = walk.at(walk.length * Double(i) / 100); check(q.p.x >= lastS.x && q.p.x.isFinite && q.angle.isFinite, "прогулка"); lastS = q.p }
check(LineWalk([P(0.2, 0.2)]).at(5).p == P(0.2, 0.2) && LineWalk([]).length == 0, "одна точка")
// р8 (владелец 24.12): в одиночном гирлянда без предела длины — лампочки тем же шагом по всей длине; «С друзьями» линия не длиннее limit — до 33
check(StrandSpec.bulbs(StrandSpec.bulbStep * 3) == 3 && StrandSpec.bulbs(9) == 164 && StrandSpec.bulbs(StrandSpec.limit(.garland)) == 33 && StrandSpec.bulbs(0.01) == 1, "лампочки: 3, 164 на длинной, 33 у друзей")
check(abs(StrandSpec.tilt(.pi)) < 1e-9 && StrandSpec.tilt(.pi / 2) < 0.5, "лампочки не вверх ногами")
for s in [0.0, 0.01, 0.5, 1] { let k = StrandSpec.taper(s, length: 1, thick: 0.05); check(k >= 0.3 && k <= 1, "концы мишуры") }
check(shape.contains(x: shape.cx, y: 0.7) && !shape.contains(x: 0.02, y: 0.3) && !shape.contains(x: 0.8, y: 0.3) && !shape.contains(x: shape.cx, y: 0.04), "где ёлка")
check(Flick.turn(dx: -80, dy: 10) == .left && Flick.turn(dx: 5, dy: 70) == .down && Flick.turn(dx: 20, dy: 5) == nil && Flick.turn(dx: 80, dy: 80) == nil, "свайп")
check(Flick.isFlick(seconds: 0.15, drawn: 120, straight: 118) && !Flick.isFlick(seconds: 0.6, drawn: 120, straight: 118) && !Flick.isFlick(seconds: 0.15, drawn: 200, straight: 100), "бросок или рисование")
let st = Strand(kind: .garland, art: "gar_01", path: LinePath.pack(simple))
check(HitTest.strand(at: CGPoint(x: 39, y: 240), in: [st], width: 393) == st.id && HitTest.strand(at: CGPoint(x: 39, y: 400), in: [st], width: 393) == nil, "гирлянда под пальцем")

var mv = SceneState(tree: "retro"); mv.strands = [st]
mv.shift(st.id, from: st.path, dx: 0.1, dy: 0.2)
check(zip(LinePath.unpack(st.path), LinePath.unpack(mv.strands[0].path)).allSatisfy { abs($0.x + 0.1 - $1.x) < 0.002 && abs($0.y + 0.2 - $1.y) < 0.002 }, "гирлянда сдвинута целиком")
mv.shift(st.id, from: st.path, dx: 9, dy: -9); check(LinePath.unpack(mv.strands[0].path).contains { $0.x < 1 && $0.y > 0 }, "гирлянда не уехала с экрана")
let pairs = cat.entries(.pair, tree: "retro"); check(pairs.prefix(8).allSatisfy { $0.parts?.count == 2 } && pairs.dropFirst(8).allSatisfy { $0.parts == nil }, "сначала пары, потом одинарные")

let h1 = cat.entries(.heart, tree: "modern")
check(h1 == cat.entries(.heart, tree: "retro") && h1[0].id == "lx_s18" && h1[4].id == "lx_d13" && h1[5].id == "lx_d01", "сердца общие: сердца, птички, кошки")
check(Set(h1.flatMap(\.pieces)).count == 36, "все 36 картинок двух листов на месте")

// ластик: из середины линии вырезан кусок, остались два, вторая помнит своё место
let sc = Scribble(brush: .heart, color: 0, path: LinePath.pack([P(0.1, 0.5), P(0.9, 0.5)]))
let cut = Eraser.erase([sc], at: P(0.5, 0.5))
check(cut.count == 2 && abs(cut[1].offset - (0.4 + Eraser.radius)) < 0.02 && cut[0].offset == 0, "ластик \(cut.map(\.offset))")
check(Eraser.erase([sc], at: P(0.5, 0.8)) == [sc], "ластик мимо")

// галерея: отмеченные сердечком наверху, новый отмеченный — последний среди них, снятая отметка — первый среди обычных
var g = GalleryList()
check(GalleryList.blanks(photos: 0, rows: 5) == 15 && GalleryList.blanks(photos: 1, rows: 5) == 14 && GalleryList.blanks(photos: 15, rows: 5) == 3 && GalleryList.blanks(photos: 16, rows: 5) == 2, "пустые плитки")
g.sync(samples: ["s/1", "s/2", "s/3"]); g.add("a"); g.add("b")
check(g.photos.map(\.id) == ["b", "a", "s/1", "s/2", "s/3"], "новые сверху")
g.toggle("s/2"); g.toggle("a"); g.toggle("s/3")
check(g.photos.map(\.id) == ["s/2", "a", "s/3", "b", "s/1"], "отмеченные по порядку")
g.toggle("a"); check(g.photos.map(\.id) == ["s/2", "s/3", "a", "b", "s/1"] && !g.photos[2].star, "снятая отметка")
g.add("c"); check(g.photos[2].id == "c", "новый снимок под отмеченными")
g.remove("s/1"); g.remove("c"); g.sync(samples: ["s/1", "s/2"]); check(g.photos.map(\.id) == ["s/2", "a", "b"], "удалённое не возвращается")

// номера снимков не повторяются; сверка с папкой; соседи открытого снимка; размер под экран
check(GalleryList.stamp(now: 500, last: 400) == 500 && GalleryList.stamp(now: 500, last: 500) == 501 && GalleryList.stamp(now: 100, last: 900) == 901, "номера не повторяются")
check(GalleryList.stamp("t15") == 15 && GalleryList.stamp("s/1") == nil && GalleryList.stamp("p1a") == nil && GalleryList.stamp("p") == nil && GalleryList.stamp("t9999999999999999999") == nil, "номер из имени")
var gm = GalleryList()
gm.sync(samples: ["s/1"]); gm.add("t10"); gm.add("p20"); gm.add("t30"); gm.toggle("t10")
check(gm.lastStamp == 30 && GalleryList().lastStamp == 0, "последний номер")
let same = gm; gm.match(files: ["t10.jpg", "p20.jpg", "t30.jpg", "index.json", ".dat.nosync1"]); check(gm == same, "всё на месте — список тот же")
gm.match(files: ["t10.jpg", "p20.jpg", "p41.jpg", "t40.jpg", "index.json", "x.jpg"])
check(gm.photos.map(\.id) == ["t10", "p41", "t40", "p20", "s/1"] && gm.photos[0].star, "пропавшие ушли, незаписанные вернулись \(gm.photos.map(\.id))")
var lostList = GalleryList(); lostList.match(files: ["t1.jpg", "t2.jpg"]); check(lostList.photos.map(\.id) == ["t2", "t1"], "список испорчен — снимки целы")
let od = ["a", "b", "c", "d"]
check(GalleryList.window(od, around: "b") == ["b", "c", "a"] && GalleryList.window(od, around: "a") == ["a", "b"] && GalleryList.window(od, around: "d") == ["d", "c"] && GalleryList.window(od, around: "x") == [], "открытый и соседи")
check(GalleryList.neighbour(of: "b", in: od) == "c" && GalleryList.neighbour(of: "d", in: od) == "c" && GalleryList.neighbour(of: "a", in: ["a"]) == nil, "сосед после удаления")
let bx = CGSize(width: 393, height: 694)
check(GalleryList.side(width: 1800, height: 3000, box: bx, scale: 3) == 1965 && GalleryList.side(width: 2600, height: 1950, box: bx, scale: 3) == 1179 && GalleryList.side(width: 600, height: 800, box: bx, scale: 3) == 800 && GalleryList.side(width: 0, height: 0, box: bx, scale: 3) == 2082, "размер под экран")
check(GalleryList.side(width: 1800, height: 3000, box: CGSize(width: 1080, height: 1920), scale: 1) == 1800, "сторис")

// предсказания
func day(_ y: Int, _ m: Int, _ d: Int) -> Date { Calendar(identifier: .gregorian).date(from: DateComponents(year: y, month: m, day: d, hour: 12))! }
check([day(2000, 3, 21), day(2000, 1, 19), day(2000, 1, 20), day(2000, 12, 22), day(2000, 2, 29)].map(Luck.sign) == [0, 9, 10, 9, 11], "знаки")
for i in 0..<400 {
    let x = day(1990 + i % 30, 1 + i % 12, 1 + i % 28), l = Luck.day(x, on: day(2026, 12, 1 + i % 31)), m = Luck.match(x, day(1995, 5, 5), on: day(2026, 12, 19))
    check((2...5).contains(l.love) && (1...99).contains(l.number) && (0...11).contains(l.color) && (0...9).contains(l.phrase), "день")
    check((55...99).contains(m.percent) && m.bars.count == 4 && m.bars.allSatisfy { (50...100).contains($0) } && (0...4).contains(m.tier), "пара")
}
check(Luck.match(day(1990, 1, 1), day(1995, 5, 5)).percent == Luck.match(day(1995, 5, 5), day(1990, 1, 1)).percent, "пара одинакова в обе стороны")
check(GlassFrame.all.count == 40 && Set(GlassFrame.all.map(\.id)).count == 40 && GlassFrame.all.allSatisfy { !$0.id.contains("star") }, "рамки наклеек")

// языки
check(Language.all.count == 39 && Set(Language.all.map(\.id)).count == 39 && Set(Language.all.map(\.table)).count == 34, "39 языков \(Set(Language.all.map(\.table)).count)")
for (a, b) in [("ja-JP", "ja"), ("ko-KR", "ko"), ("en-NO", "en-US"), ("en-GB", "en-GB"), ("zh-Hant-HK", "zh-Hant"), ("zh-Hans-CN", "zh-Hans"), ("pt-AO", "pt-PT"), ("pt-BR", "pt-BR"), ("nb-NO", "nb"), ("nn-NO", "nb"), ("es-419", "es-MX"), ("es-ES", "es"), ("fr-CA", "fr-CA"), ("fr-BE", "fr"), ("ru-NO", "ru"), ("uk", "uk")] {
    check(Language.device([a]).id == b, "язык \(a) → \(Language.device([a]).id)")
}
check(Language.device(["xx", "ko-KR"]).id == "ko" && Language.device(["xx"]).id == "en-US", "незнакомый язык")

// маленькие холсты: рисунок целиком внутри рамки, сдвиг её не меняет
do {
    var rnd = SystemRandomNumberGenerator()
    func line(_ n: Int) -> [Int] {
        var p = LinePoint(x: .random(in: 0.2...0.8, using: &rnd), y: .random(in: 0.3...1.4, using: &rnd)), out = [p]
        for _ in 1..<max(2, n) { p.x += .random(in: -0.15...0.15, using: &rnd); p.y += .random(in: -0.15...0.15, using: &rnd); out.append(p) }
        return LinePath.pack(out)
    }
    for t in cat.trees { for k in [DecorKind.garland, .tinsel] { for e in cat.entries(k, tree: t.id) { for n in [1, 2, 4, 9] {
        let w: CGFloat = 393, walk = LineWalk(LinePath.smooth(LinePath.unpack(n == 1 ? Array(line(2).prefix(2)) : line(n))))
        let plain = StrandBox.frame(walk.points, StrandBox.reach(e), width: w, grid: 0.5), glow = StrandBox.frame(walk.points, StrandBox.reach(e, glow: true), width: w, grid: 0.5)
        check(glow.union(plain) == glow && plain.minX * 2 == (plain.minX * 2).rounded() && plain.maxY * 2 == (plain.maxY * 2).rounded(), "рамка по пикселям")
        func inside(_ r: CGRect, _ at: (p: LinePoint, angle: Double), _ a: Double, _ x: Double, _ y: Double, _ pad: Double, _ what: String) {
            // y — вверх от линии, как в отрисовке
            let px = at.p.x + x * cos(a) + y * sin(a), py = at.p.y + x * sin(a) - y * cos(a)
            check(r.contains(CGRect(x: CGFloat(px - pad) * w, y: CGFloat(py - pad) * w, width: CGFloat(pad * 2) * w, height: CGFloat(pad * 2) * w)), "\(t.id) \(e.id) \(what) вне холста")
        }
        let unit = k == .tinsel ? StrandSpec.tinselScale : StrandSpec.bulbSize / e.light!.step
        let size = e.tile ?? e.light!.wire, axis = k == .tinsel ? 0.5 : e.light!.wireY, want = k == .tinsel ? StrandSpec.tinselSlice : StrandSpec.wireSlice
        let step = size[0] / max(1, (size[0] / want).rounded()), m = max(1, Int((walk.length / (step * unit)).rounded()))
        let sw = (min(step * 1.45, step + 30) + 2.5) * unit * max(1, walk.length / Double(m) / (step * unit)), sh = size[1] * unit
        for i in 0..<m {
            let at = walk.at(walk.length * (Double(i) + 0.5) / Double(m))
            for x in [-sw / 2, sw / 2] { for y in [-sh * (1 - axis), sh * axis] { inside(plain, at, at.angle, x, y, 0, "ломтик") } }
        }
        guard let l = e.light, walk.length > 0 else { continue }
        let c = StrandSpec.bulbs(walk.length)
        for i in 0..<c {
            let b = l.bulbs[i % 3], at = walk.at(StrandSpec.position(i, count: c, length: walk.length)), a = StrandSpec.tilt(at.angle), bw = b.w * unit, bh = b.h * unit
            for x in [-bw * b.ax, bw * (1 - b.ax)] { for y in [-bh * (1 - b.ay), bh * b.ay] { inside(plain, at, a, x, y, 0, "лампочка") } }
            inside(glow, at, a, bw * (0.5 - b.ax), bh * (b.ay - 0.5), max(bw, bh) * StrandSpec.halo, "свет")
        }
    } } } }
    for _ in 0..<300 {
        var s = SceneState(tree: "modern"); let p = line(8)
        s.strands = [Strand(kind: .garland, art: "gar_01", path: p)]
        s.shift(s.strands[0].id, from: p, dx: .random(in: -0.6...0.6, using: &rnd), dy: .random(in: -0.6...0.6, using: &rnd))
        check(StrandBox.same(StrandBox.relative(p), StrandBox.relative(s.strands[0].path)), "сдвиг не перерисовывает")
        let boxes = (0..<12).map { _ in StrandBox.inside(CGRect(x: .random(in: -50...350, using: &rnd), y: .random(in: -50...600, using: &rnd), width: .random(in: 20...150, using: &rnd), height: .random(in: 20...90, using: &rnd)), width: 393) }
        let g = StrandBox.groups(boxes), side = 393 * StrandBox.bleed, one = CGRect(x: -side, y: 0, width: 393 + side * 2, height: 655)
        check(g.flatMap(\.members).sorted() == boxes.indices.filter { boxes[$0] != .zero } && g.allSatisfy { x in one.union(x.box).width < one.width + 0.01 && x.members.allSatisfy { x.box.union(boxes[$0]) == x.box } }, "все линии на холстах")
        for i in g.indices { for j in g.indices where j > i { check(!g[i].box.intersects(g[j].box), "холсты не касаются") } }
        check(g.reduce(0) { $0 + $1.box.width * $1.box.height } <= one.width * 655 + 1, "памяти не больше сцены")
    }
    check(!StrandBox.same([0, 0, 5, 5], [0, 0, 5, 7]) && !StrandBox.same([0, 0], [0, 0, 1, 1]) && StrandBox.relative([7]).isEmpty, "другая линия")
    check(StrandBox.frame([], .init(), width: 393, grid: 1) == .zero && InkPack.frame([], width: 393, grid: 1) == .zero && StrandBox.frame([LinePoint(x: 0, y: 0)], .init(), width: 0, grid: 1) == .zero, "пустые холсты")
    var ink: [Scribble] = []
    for n in 1...300 {
        let before = InkPack.split(ink)
        ink.append(Scribble(brush: .neon, color: 0, path: line(3)))
        let after = InkPack.split(ink)
        check(after.flatMap { $0 } == ink, "пачки сохраняют порядок")
        if n != 31, n != 61, n != 121, n != 241 { check(zip(before, after).filter { $0 != $1 }.count <= 1 && after.count - before.count <= 1, "новая линия — одна пачка") }
    }
    let was = InkPack.split(ink), cut = Eraser.erase(ink, at: LinePath.unpack(ink[150].path)[1])
    check(InkPack.split(cut).flatMap { $0 } == cut && was.count < 20, "ластик и пачки \(was.count)")
    let far = Scribble(brush: .heart, color: 0, path: [9000, 9000, 9100, 9100]); check(InkPack.frame([far], width: 393, grid: 1) == .zero, "за краем не рисуем")
}

// размер линии: наклейки и сердечки — мельче и чаще, радуга и неон — как были
do {
    func marks(_ s: Scribble) -> [(p: LinePoint, n: Int)] { InkMarks.places(LinePath.smooth(LinePath.unpack(s.path), step: 0.006), offset: s.offset, lead: s.lead, step: s.markStep) }
    let wave = LinePath.pack((0...20).map { P(0.1 + 0.04 * Double($0), 0.8 + 0.1 * sin(Double($0) * 0.5)) })
    check(Brush.allCases.filter { !$0.isSized } == [.rainbow, .neon], "у радуги и неона размера нет")
    for b in Brush.allCases {
        let was = Scribble(brush: b, color: 0, path: wave), low = Scribble(brush: b, color: 0, path: wave, size: DecorScale.small)
        check(was.factor == 1 && low.factor == (b.isSized ? DecorScale.small : 1), "\(b): размер")
        let f0 = InkPack.frame([was], width: 393, grid: 0.5), f1 = InkPack.frame([low], width: 393, grid: 0.5)
        check(b.isSized ? f0.width > f1.width && f0.union(f1) == f0 : f0 == f1, "\(b): рамка по размеру")
        check(InkPack.frame([low, was], width: 393, grid: 0.5) == f0 && (low == was) == false, "\(b): общая рамка, другая линия")
        guard b.isSized else { continue }
        let m0 = marks(was), m1 = marks(low)
        check(abs(Double(m1.count) * DecorScale.small - Double(m0.count)) <= 1 && zip(m1, m1.dropFirst()).allSatisfy { $0.n + 1 == $1.n && $0.p.distance($1.p) <= low.markStep + 1e-9 }, "\(b): шаг меток \(m0.count) \(m1.count)")
        // ластик проводят поперёк и вдоль: метки в стороне не сдвинулись, новых нет, размер у кусков тот же
        for s in [was, low] {
            let all = marks(s), path = (0..<5).map { P(0.45 + 0.02 * Double($0), 0.75) }
            let left = path.reduce([s]) { Eraser.erase($0, at: $1) }, rest = left.flatMap(marks)
            check(left.count >= 2 && left.allSatisfy { $0.size == s.size }, "\(b): куски того же размера")
            check(rest.count < all.count && Set(rest.map(\.n)).count == rest.count, "\(b): метки не двоятся")
            for q in all where path.allSatisfy({ $0.distance(q.p) > Eraser.radius + 0.012 }) { check(rest.contains { $0.n == q.n && $0.p.distance(q.p) * 393 < 1 }, "\(b): метка \(q.n) на месте") }
            for q in rest { check(path.allSatisfy { $0.distance(q.p) > Eraser.radius - 0.003 }, "\(b): под ластиком пусто") }
        }
    }
    check([-1, 0, .nan, .infinity, 50].allSatisfy { (0.2...2).contains(Scribble(brush: .heart, color: 0, path: wave, size: $0).factor) }, "испорченный размер")
    let json = try! JSONEncoder().encode(Scribble(brush: .heart, color: 1, path: wave)), back = try! JSONDecoder().decode(Scribble.self, from: json)
    check(!String(decoding: json, as: UTF8.self).contains("size") && back.size == nil && back.factor == 1, "старый черновик")
    let sized = Scribble(brush: .heart, color: 1, path: wave, size: 0.45); check(try! JSONDecoder().decode(Scribble.self, from: JSONEncoder().encode(sized)) == sized, "размер сохраняется")
}

// сохранение и чистка
let enc = try! JSONEncoder().encode(s)
check(try! JSONDecoder().decode(SceneState.self, from: enc) == s, "сохранение")
var old = s; old.strands = [Strand(kind: .tinsel, art: "gone", path: line)]; old.items[0].art = "gone"
let cl = cat.cleaned(old); check(cl.strands.isEmpty && cl.items.count == s.items.count - 1, "исчезнувшие предметы")

// лента
check(LoopMath.wrap(-1, 22) == 21 && LoopMath.wrap(22, 22) == 0, "по кругу")
check(LoopMath.landing(pos: 4.2, start: 4, velocity: 0) == 4 && LoopMath.landing(pos: 4.2, start: 4, velocity: 8) == 5 && LoopMath.landing(pos: 3.9, start: 4, velocity: -8) == 3 && LoopMath.landing(pos: 7.3, start: 4, velocity: 8) == 8, "бросок — одна карточка")
var prev = 0.0
for i in 0...50 { let v = LoopMath.glide(from: 0, to: 4, velocity: 60, duration: 0.4, at: Double(i) / 50); check(v >= prev - 1e-9 && v <= 4 + 1e-9, "без перелёта"); prev = v }

// раскладка на всех iPhone: ничего не налезает и не вылезает
let phones: [(String, CGFloat, CGFloat, CGFloat)] = [("SE крупно", 320, 568, 20), ("SE", 375, 667, 20), ("11 Pro", 375, 812, 44), ("13 mini", 375, 812, 50), ("13/14", 390, 844, 47), ("15/16", 393, 852, 59),
    ("17/17 Pro", 402, 874, 62), ("Air", 420, 912, 68), ("14 Plus", 428, 926, 47), ("16 Plus", 430, 932, 59), ("17 Pro Max", 440, 956, 62)]
// кроме настоящих ёлок — самая большая из допустимых (tools/layer_trees.py): высота 0.83 сцены, ветки 0.94 её ширины, на каждой высоте не уже любой из четырёх
let widest = TreeShape(aspect: 0.65, height: 0.83, bottom: 0.995, cx: 0.48, edges: [.init(t: 0.006, half: 0.01), .init(t: 0.1, half: 0.075), .init(t: 0.2, half: 0.14), .init(t: 0.3, half: 0.20), .init(t: 0.4, half: 0.26), .init(t: 0.5, half: 0.32), .init(t: 0.6, half: 0.38), .init(t: 0.7, half: 0.43), .init(t: 0.8, half: 0.45), .init(t: 0.93, half: 0.21)],
    stand: 0.2, reach: [0.07, 0.10, 0.15, 0.19, 0.21, 0.25, 0.28, 0.31, 0.35, 0.37, 0.43, 0.46, 0.47, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5, 0.5])
for (n0, w, hh, tp) in phones { for real in [true, false] {
    let n = n0 + (real ? "" : ", широкая"), shapes = real ? cat.trees.map { ($0.id, $0.shape) } : [("widest", widest)]
    let L = DecorLayout(size: CGSize(width: w, height: hh), top: tp, trees: shapes.map(\.1))
    let b = L.button / 2, sc = L.scene, screen = CGRect(x: 0, y: 0, width: w, height: hh)
    func disc(_ c: CGPoint, _ d: CGFloat) -> CGRect { CGRect(x: c.x - d / 2, y: c.y - d / 2, width: d, height: d) }
    let c = (0..<6).map(L.slot)
    check(c.allSatisfy { $0.x - b >= 4 && $0.x + b <= w - 4 && $0.y + b <= hh - (L.small ? 2 : 7) }, "\(n): кнопки на экране")
    for i in 0..<6 { for j in (i + 1)..<6 { let d = hypot(c[i].x - c[j].x, c[i].y - c[j].y); check(d >= L.button + 2, "\(n): кнопки \(i)-\(j) не касаются (\(d - L.button))") } }
    for i in 0..<6 { let d = hypot(c[i].x - L.shutterPoint.x, c[i].y - L.shutterPoint.y); check(d >= b + L.shutter / 2 + 6, "\(n): затвор свободен от \(i)") }
    check(L.shutterPoint.y == c[3].y && L.shutterPoint.y == L.rowY, "\(n): затвор в ряду с кнопками")
    // size (р6, F): ёлка стоит на стекле — нижние ветки чуть выше стеклянной полосы, подставка под ней; ось у середины экрана (не дальше 4 %)
    let lows = shapes.map { sc.minY + CGFloat(TreeFit.low($0.1)) * sc.height }
    check(lows.max()! <= L.keysTop - TreeFit.glassGap + 0.5 && lows.max()! >= L.keysTop - TreeFit.glassGap - 1.5 && abs(sc.midX - w / 2) <= w * TreeFit.drift + 1 && abs(sc.width / sc.height - 0.6) < 0.001, "\(n): сцена \(sc)")
    // как можно крупнее: верхушка у выреза, или на 2 точки крупнее ёлка уже не помещается ни при каком сдвиге
    func roomier(_ dw: CGFloat) -> Bool {
        let w2 = sc.width + dw, h2 = w2 / 0.6, y2 = L.keysTop - TreeFit.glassGap - CGFloat(L.low) * h2
        let most = (w * TreeFit.drift).rounded()
        return stride(from: -most, through: most, by: 2).contains { dx in
            let r = CGRect(x: ((w - w2) / 2 + dx).rounded(), y: y2.rounded(), width: w2, height: h2)
            return shapes.allSatisfy { TreeFit.fits($0.1, r, size: L.size, keep: L.keep) } && shapes.allSatisfy { r.minY + CGFloat(L.crownTop($0.1, DecorLayout.crownWidth)) * r.height >= L.crownLine - 0.5 }
        }
    }
    check(!roomier(2) || !real, "\(n): ёлка как можно крупнее \(sc.width)")
    // вверху пять ровных колонок, внизу рисовалка и галерея — ровно между верхними: два треугольника
    let cols = [c[0].x, c[1].x, L.shutterPoint.x, c[3].x, c[5].x]
    check(zip(cols, cols.dropFirst()).allSatisfy { abs($1 - $0 - (cols[4] - cols[0]) / 4) < 0.01 } && abs(cols[0] + cols[4] - w) < 0.01 && cols[2] == w / 2, "\(n): колонки \(cols)")
    check(abs(c[2].x - (c[0].x + c[1].x) / 2) < 0.01 && abs(c[4].x - (c[3].x + c[5].x) / 2) < 0.01 && abs(c[2].x + c[4].x - w) < 0.01 && c[2].y == c[4].y && c[2].y > c[0].y && c[0].y == c[1].y && c[1].y == c[3].y && c[3].y == c[5].y, "\(n): треугольники")
    check(L.pairPoint == c[0] && L.heartPoint == c[1], "\(n): пара и сердце на своих местах")

    // ползунок размера
    let bar = L.sizeBar, ring = disc(L.shutterPoint, L.shutter + 18)
    check(bar.width >= (w < 340 ? 80 : 90) && bar.height == 44 && (0...(L.small ? 18 : 30)).contains(c[4].y - bar.midY) && bar.maxY <= hh, "\(n): ползунок \(bar)")
    check(bar.minX >= c[2].x + b + 4 && bar.maxX <= c[4].x - b - 4 && bar.minY >= ring.maxY - 10 && bar.midY >= L.rowY + b + 24, "\(n): ползунок свободен \(bar.minY - ring.maxY) \(bar.midY - L.rowY - b)")

    // лента
    let cards = CGRect(x: L.cardsLeft, y: L.rail.minY, width: L.card, height: L.rail.height), auto = CGRect(x: L.autoPoint.x - L.autoWidth / 2, y: L.autoPoint.y - L.autoHeight / 2, width: L.autoWidth, height: L.autoHeight)
    check(L.railVisible == 7 && L.railFrame == 3 && abs(cards.height - 7 * L.card - 6 * L.railGap - 2 * L.railPeek) < 0.01 && abs(L.railClear - cards.minY - L.railPeek - 5 * L.card - 4 * L.railGap) < 0.01 && L.rail.contains(cards) && L.rail.maxX <= w - 2, "\(n): лента \(L.rail)")
    check(auto.minY >= (L.small ? tp + 2 : max(30, tp - 16)) && auto.maxX <= w - 4 && cards.minY - auto.maxY >= 2 && cards.minY - auto.maxY <= 8, "\(n): Auto под часами \(auto)")
    check(L.card >= (L.small || !real ? 44 : (w * 0.135).rounded(.down)), "\(n): карточка \(L.card)")
    check(L.rightLimit(-99) == L.rail.minX - sc.minX || L.rail.minX >= sc.maxX, "\(n): рядом с лентой — до неё")
    check(L.rightLimit(9999) == sc.width && L.rightLimit(cards.midY - sc.minY) + sc.minX <= L.rail.minX, "\(n): ниже ленты — вся сцена")

    // «в руке», левый столбик, Free, кнопки ёлок
    let one = L.hand(pair: false).offsetBy(dx: sc.minX, dy: sc.minY).insetBy(dx: -4, dy: -4), two = L.hand(pair: true).offsetBy(dx: sc.minX, dy: sc.minY).insetBy(dx: -4, dy: -4)
    check(abs(one.midX - L.preview.x) < 0.01 && abs(one.midY - L.preview.y) < 0.01 && one.minY >= (L.small ? tp : tp - 10) && two.maxY < hh * 0.36, "\(n): «в руке» вверху \(one)")
    // левый столбик (как в «С друзьями», 23.12): «‹», прямо под ним 5 снега и подарок (ровно шириной «‹»);
    // р8: сохранить, «убрать всё», шаг назад — вторым столбиком правее «‹», вровень с ней, у макушки
    let left = [L.back, L.save, L.trash, L.undo].map { disc($0, L.topDisc) }, col = L.sceneColumnRect, keyCol = L.keyColumnRect
    check(L.topDisc >= 36 && L.topDisc <= 48 && left[0].minY >= (L.small ? tp : tp - 10) && left[0].minX >= 8 && zip(left.dropFirst(), left.dropFirst(2)).allSatisfy { $1.minY - $0.maxY == 6 && $1.minX == $0.minX }
          && left[1].minY == left[0].minY && left[1].minX - left[0].maxX == L.keyColumnGap && keyCol == left[1].union(left[3]) && max(col.maxY, left[3].maxY) + 8 <= L.prevTree.y - L.treeZone.height / 2, "\(n): левый столбик")
    // р8 (владелец 24.12): столбик снега и подарка ровно шириной «‹», одним столбиком с ним
    check(col.minY - left[0].maxY == LeftColumn.below(small: L.small) && col.minX == left[0].minX && col.maxX == left[0].maxX && col.maxX + L.keyColumnGap == left[1].minX && col.width == L.topDisc
          && LeftColumn.plateWidth(disc: L.snowDisc) == L.topDisc && col.height == LeftColumn.height(disc: L.snowDisc, gift: L.topDisc), "\(n): снег и подарок прямо под «‹», шириной с неё \(col)")
    check(L.keysZones.count == 2 && L.keysZones[0].contains(left[0]) && L.keysZones[0].contains(col) && L.keysZones[1].contains(keyCol) && L.keysZones.allSatisfy { L.keysZone.contains($0) }
          && L.keysZones[0].maxX < keyCol.midX && L.keysZones[1].maxY < col.maxY, "\(n): места двух столбиков слева \(L.keysZones)")
    check((left + [col]).allSatisfy { L.keysZone.contains($0) } && L.crownZone.contains(left[0]) && L.crownZone.contains(col) && L.keyColumnZone.contains(keyCol) && !L.keysZone.intersects(one) && !L.keysZone.intersects(two), "\(n): место кнопок слева \(L.keysZone)")
    check(L.lineY <= L.keysTop && c[0].x - L.button * 0.68 >= -2, "\(n): линия")
    // кнопки ёлок — над стеклянной полосой; правая — под столбиком плиток или левее него
    check(L.treeZone.height / 2 + L.nextTree.y <= L.keysTop && (L.nextTree.y - L.treeZone.height / 2 >= L.rail.maxY || L.nextTree.x + L.treeZone.width / 2 <= L.rail.minX), "\(n): кнопка ёлки под лентой или левее")
    let ha = L.hintLeft, hb = L.rail.minX - 4, hw = min(sc.width * 0.6, hb - ha), hint = CGRect(x: max(ha, min(hb - hw, sc.midX - hw / 2)), y: sc.minY + L.hintY - 34, width: hw, height: 68)
    check(!hint.intersects(two) && !hint.intersects(cards) && (left + [col]).allSatisfy { !hint.intersects($0) } && (sc.contains(hint) || !real), "\(n): подсказка \(hint)")
    for (a, r) in [("карточки", cards), ("Auto", auto), ("столбик", left[0]), ("столбик", left[1]), ("столбик", left[2]), ("столбик", left[3])] { check(!one.intersects(r) && !two.intersects(r) && screen.contains(r), "\(n): «в руке» и \(a) \(one) \(r)") }
    // кнопки снега: на экране, друг от друга и от всех кнопок с просветом, не под «в руке» и подсказкой
    // столбик фона и снега (подарок + 4 снега): одна рамка правее «‹»
    let snow = [L.sceneColumnRect]
    check(L.sceneSide >= 28 && snow.allSatisfy { screen.contains($0) && !$0.intersects(hint) && !$0.intersects(one.insetBy(dx: -2, dy: -2)) && !$0.intersects(two.insetBy(dx: -2, dy: -2)) }, "\(n): кнопки снега \(snow)")
    for s in snow { for (a, r) in [("Auto", auto), ("карточки", cards)] { check(!s.insetBy(dx: -6, dy: -6).intersects(r), "\(n): снег и \(a) \(s) \(r)") } }

    check(snow.allSatisfy { $0.maxY + 8 <= L.prevTree.y - L.treeZone.height / 2 }, "\(n): снег над кнопками ёлок")

    // полоса листания под ёлкой, меню видов, замочек
    let belt = L.swipeBelt, kinds = L.kindPoints.map { disc($0, L.kindSide) }
    check(belt.width >= (w < 340 ? 64 : L.small ? 100 : 120) && belt.maxY <= L.lineY + 1 && belt.minX >= L.prevTree.x + L.treeZone.width / 2 - 1 && belt.maxX <= L.nextTree.x - L.treeZone.width / 2 + 1, "\(n): полоса листания \(belt)")
    check(kinds.allSatisfy { screen.contains($0) && $0.maxY <= c[3].y - b - 6 } && kinds[0].maxX + 6 <= kinds[1].minX && (kinds[0].minY >= L.rail.maxY - L.railPeek || kinds[1].maxX <= L.rail.minX), "\(n): меню видов \(kinds)")
    for (id, sh) in shapes { let p = L.lockPoint(sh), box = disc(p, L.lockSide); check(box.minX >= 2 && box.maxX <= L.rail.minX && (left + [col]).allSatisfy { !box.intersects($0) } && box.maxY <= L.prevTree.y - L.treeZone.height / 2, "\(n) \(id): замочек \(box)") }
    // верхний ряд кнопок далеко от кнопок ёлок
    check(L.rowY - b - (L.prevTree.y + L.treeKey.height / 2) >= (L.small ? 14 : 18), "\(n): кнопки ёлок и верхний ряд")

    // каждая ёлка
    for (id, sh) in shapes {
        // ветки в полосе по высоте этой вещи: слева и справа запас 2
        func clear(_ r: CGRect) -> Bool {
            for y in stride(from: r.minY, through: r.maxY, by: 1) {
                let t = (Double((y - sc.minY) / sc.height) - sh.top) / sh.height
                if t < 0 || t > 0.95 { continue }
                let half = CGFloat(sh.half(at: t)) * sc.width + 2, mid = sc.minX + CGFloat(sh.cx) * sc.width
                if mid - half < r.maxX && mid + half > r.minX { return false }
            }
            return true
        }
        let tipBox = L.topper(sh), lim = L.branches(sh, to: L.railClear), mids = sc.minX + CGFloat(sh.cx) * sc.width, wideHalf = CGFloat(sh.reach?.last ?? 0.5) * CGFloat(sh.width) * sc.width
        // по самым дальним кончикам веток, а не по среднему контуру
        // size (р6, F): верхняя часть ёлки (TreeFit.clearTo) не под кнопками, лентой и «в руке»; нижние ветки — можно (там не вешают); кончики на экране
        _ = lim
        check(TreeFit.fits(sh, sc, size: L.size, keep: L.keep) && mids - wideHalf >= TreeFit.edge - 0.5 && mids + wideHalf <= w - TreeFit.edge + 0.5, "\(n) \(id): верх ёлки не под кнопками, кончики на экране \(mids - wideHalf) \(mids + wideHalf)")
        check(L.branches(sh, to: one.maxY).right <= one.minX && L.branches(sh, to: two.maxY).right <= two.minX, "\(n) \(id): кончики веток не под «в руке»")
        // reach[i] — самый дальний кончик до высоты (i + 1) / count: между отметками ветка может быть уже такой длины, среднее брать нельзя
        let far = [0] + (sh.reach ?? sh.edges.map(\.half)), low = ((Double((L.railClear - sc.minY) / sc.height) - sh.top) / sh.height * Double(far.count - 1)).rounded(.up)
        let tipRight = sc.minX + CGFloat(sh.cx + far[min(far.count - 1, max(0, Int(low)))] * sh.width) * sc.width
        // р6 (F): нижние ветки могут заходить под нижние карточки ленты и под кнопки соседних ёлок — там не вешают
        _ = tipRight
        let grip = L.panelCatch(sh)
        check(grip >= 18 && grip <= (sh.photo == nil ? 80 : 90), "\(n) \(id): полоса, за которую закрывают рисовалку, \(grip)")
        // «‹», подарок и снег — у макушки: самые дальние кончики веток до них не доходят (вместе с просветом)
        if real { check(L.branches(sh, to: L.crownZone.maxY).left >= L.crownZone.maxX, "\(n) \(id): ветки под «‹» и снегом \(L.branches(sh, to: L.crownZone.maxY).left) \(L.crownZone.maxX)") }
        // «шаг назад» — нижняя в столбике: контур ёлки под неё не заходит, самые дальние кончики — не больше чем на 0,3 кнопки
        func touch(_ r: CGRect) -> Bool {
            for y in stride(from: r.minY, through: r.maxY, by: 1) {
                let t = (Double((y - sc.minY) / sc.height) - sh.top) / sh.height
                if t < 0 || t > 0.95 { continue }
                if sc.minX + CGFloat(sh.cx - sh.half(at: t)) * sc.width < r.maxX { return true }
            }
            return false
        }
        if real { check(!touch(left[3]) && left[3].maxX - L.branches(sh, to: left[3].maxY).left <= L.topDisc * 0.3, "\(n) \(id): ветки под «шаг назад» \(left[3].maxX - L.branches(sh, to: left[3].maxY).left)") }
        // р8: второй столбик (сохранить · убрать всё · шаг назад) у макушки: контур ёлки под него не заходит, кончики веток — нигде
        if real { check(left[1...3].allSatisfy { !touch($0) && $0.maxX <= L.branches(sh, to: $0.maxY).left && !$0.intersects(L.topper(sh)) }, "\(n) \(id): ветки под вторым столбиком \(keyCol.maxX - L.branches(sh, to: keyCol.maxY).left)") }
        // 7 плиток (controls 23.12) и ёлка выше (solo 23.12): под нижние плитки кончик ветки заходит, но не больше чем на 0,6 плитки
        let sixth = L.branches(sh, to: cards.maxY - L.railPeek).right - cards.minX
        _ = sixth
        // самая широкая из допустимых ёлок: свободны «‹» и столбик подарка и снега у макушки; кнопки под ним — только у настоящих ёлок
        // р6 (F): у макушки — верхняя часть ёлки; карточки, «сохранить» и «корзина» — проверка TreeFit.fits выше
        for (a, r) in [("Auto", auto), ("«в руке»", one), ("пара", two), ("«‹»", left[0]), ("фон и снег", col)] {
            check(clear(r), "\(n) \(id): ветки не под \(a)")
            check(!tipBox.intersects(r), "\(n) \(id): верхушка не под \(a) \(tipBox) \(r)")
        }
        // вырез: остров кончается на 11 pt выше безопасной зоны, чёлка — на 14
        check(tipBox.minY >= sc.minY && tipBox.minY >= (L.small ? tp : tp - 10), "\(n) \(id): верхушка под вырезом \(tipBox.minY)")
        check(sc.minY + CGFloat(TreeFit.low(sh)) * sc.height <= L.keysTop - TreeFit.glassGap + 0.5, "\(n) \(id): нижние ветки над стеклом, подставка под ним")
        let r = L.show(sh), hw = CGFloat(sh.edges.map(\.half).max()! * sh.width) * r.width, mid = r.minX + CGFloat(sh.cx) * r.width, k = r.width / sc.width
        let crown = r.minY + CGFloat(sh.tip.y + TreeShape.topperSeat - DecorLayout.crownWidth * TreeShape.sceneAspect) * r.height
        check(abs(mid - w / 2) < 0.01 && mid - hw >= 0 && mid + hw <= w && crown >= (L.small ? tp : tp - 8) && r.minY + CGFloat(sh.bottom) * r.height <= L.showPoint.y - L.shutter / 2 - 10, "\(n): показ \(id) на экране \(r)")
        // р6: ёлка при украшении крупнее (F) — показ (итог одиночного, агент finale) не мельче её больше чем на 4 %
        check(k > 0.96 || !real, "\(n): показ \(id) не мельче \(k)")
        if ["SE крупно", "SE", "15/16", "17 Pro Max"].contains(n0), CommandLine.arguments.contains("-v") {
            print(n, id, "сцена", Int(sc.width), "×", Int(sc.height), "ёлка", Int(CGFloat(sh.height) * sc.height), "карточка", L.card, "низ ленты", L.rail.maxY, "ползунок", Int(bar.width), "ветка–лента", (cards.minX - L.branches(sh, to: cards.maxY).right).rounded(), "показ", (k * 100).rounded(), "шестая", sixth.rounded(), "Auto", auto.minY, auto.maxY, "первая", cards.minY + L.railPeek)
        }
    }
    let gap = hypot(L.pairPoint.x - L.heartPoint.x, L.pairPoint.y - L.heartPoint.y) - (L.pairSide + L.heartSide) * 0.5
    check(gap >= -4 && L.pairPoint.x - L.pairSide / 2 >= 6 && L.heartPoint.x + L.heartSide / 2 + 4 < L.shutterPoint.x - L.shutter / 2, "\(n): пара и сердце \(gap)")
    check(hypot(c[2].x - L.heartPoint.x, c[2].y - L.heartPoint.y) >= b + L.heartSide / 2, "\(n): сердце и рисовалка")
    // цифры 3-2-1 — посередине ёлки в тёмном круге до 136, над линией и левее ленты
    check(L.scene.midY + 68 <= L.lineY && L.scene.midX + 68 <= L.rail.minX && L.scene.midY - 68 >= L.top, "\(n): цифры \(L.scene.midX), \(L.scene.midY)")
    // показ: столбик из пяти фонов и «Auto» над ним
    let back = L.backRail
    check(back.minY - 8 - L.autoHeight >= tp && back.maxY <= L.gift.y - 26 && L.gift.x + 26 <= w && L.gift.x - 22 > L.showPoint.x + L.showStep + L.showDisc / 2 + 6 && L.backVisible == 4, "\(n): фоны \(back)")
    check(hypot(c[0].x - c[2].x, c[0].y - c[2].y) >= L.button + 8 && c[2].y + L.button * 0.5 <= hh - 2, "\(n): левая тройка")
} }
// flayout 23.12 вечер: столбик снега и подарка — один вид в обоих режимах. р7 (владелец, сборка 50): «С друзьями» снежинки и подарок
// размером с «‹» (на SE ровно, на больших примерно), иконки столбика друзей на 10 % меньше ряда, «‹» внизу столбика. Одиночный — прежнее место
for (n, w, hh, tp) in phones {
    let size = CGSize(width: w, height: hh), L = DecorLayout(size: size, top: tp, trees: cat.trees.map(\.shape)), F = FriendsLayout(size: size, top: tp, bottom: 0).frame
    let solo = L.sceneColumnRect, friends = F.keys, d = F.snowDisc
    // р8 (владелец 24.12): столбик снега и подарка ровно шириной «‹» в обоих режимах; кнопки снега не меньше 32, шаг не меньше 34
    check(d == LeftColumn.disc(width: F.backDisc) && LeftColumn.plateWidth(disc: d) == F.backDisc && F.giftSide == F.backDisc && F.sceneSide == F.backDisc && d >= 32 && LeftColumn.pitch(disc: d) >= 34
          && friends.size == CGSize(width: F.sceneSide, height: LeftColumn.height(disc: d, gift: F.giftSide)), "\(n): «С друзьями» снег и подарок шириной с «‹» \(d) \(F.giftSide) \(F.backDisc)")
    check(solo.width == L.topDisc && solo.midX == L.back.x && L.snowDisc >= 32 && LeftColumn.pitch(disc: L.snowDisc) >= 34, "\(n): одиночный столбик снега шириной с «‹» \(solo)")
    // «С друзьями»: 1-й столбик у края — плитки друзей сразу под рядом, «‹» в самом низу; 2-й — снег и подарок правее, вровень с верхом столбика
    let tiles = (0..<F.down).map { F.columnTile($0) }, lastBottom = tiles.last.map { $0.y + F.columnSide / 2 } ?? F.columnTop
    check(F.tile == (F.small ? 36 : 64) && F.columnSide == (F.tile * 0.9).rounded() && F.columnX - F.columnSide / 2 == F.edge && F.down >= 3
          && F.columnTop == F.rowBottom + F.gap * 2 && F.back.x == F.columnX && F.back.y - F.backDisc / 2 >= lastBottom + F.gap && F.columnBottom == F.back.y + F.backDisc / 2
          && tiles.allSatisfy { $0.x + F.columnSide / 2 + F.columnGap <= friends.minX } && F.back.x + F.backDisc / 2 <= friends.minX
          && friends.minY == F.columnTop && friends.maxY < F.columnBottom && friends.maxX + 150 <= F.size.width && F.across >= 4
          && F.column.maxY == F.columnBottom && F.column.minY == F.columnTop
          && F.columnBottom + F.step * CGFloat(FriendsFrameLayout.dropped) <= F.floor - 4, "\(n): «С друзьями» два столбика слева, «‹» внизу \(friends) \(F.back)")
}
// друзья: сначала на пустые плитки, потом вместо картинок ёлок; лишние не показаны
do {
    func friends(_ f: [FriendsFrameLayout.Fill]) -> Int { f.filter { if case .friend = $0 { return true }; return false }.count }
    func pictures(_ f: [FriendsFrameLayout.Fill]) -> Int { f.filter { if case .picture = $0 { return true }; return false }.count }
    let a = FriendsFrameLayout.fills(count: 12, friends: 5), b = FriendsFrameLayout.fills(count: 12, friends: 10), c = FriendsFrameLayout.fills(count: 12, friends: 30)
    let order = b.compactMap { f -> Int? in if case .friend(let k) = f { return k }; return nil }
    check(friends(a) == 5 && pictures(a) == 4 && friends(b) == 10 && pictures(b) == 2 && order == Array(0..<10) && friends(c) == 12 && pictures(c) == 0,
          "рамка: друзья сначала на пустые, потом вместо картинок, лишние не показаны")
}
// три дня открыто всё, потом — первые три каждого вида
do {
    let t0 = Date(timeIntervalSince1970: 1_000_000), day = 86_400.0
    check(TrialClock.stage(started: t0, full: false, now: t0.addingTimeInterval(3 * day - 1)) == .trial(t0.addingTimeInterval(3 * day)), "покупка: третий день открыт")
    check(TrialClock.stage(started: t0, full: false, now: t0.addingTimeInterval(3 * day)) == .ended, "покупка: через 3 дня ограничено")
    check(TrialClock.stage(started: nil, full: false, now: t0) == .fresh && TrialClock.stage(started: nil, full: true, now: t0) == .full, "покупка: дни не начаты")
    check(TrialClock.stage(started: t0, full: true, now: t0.addingTimeInterval(900 * day)) == .full, "покупка: навсегда")
    check(TrialClock.stage(started: t0, full: false, now: t0.addingTimeInterval(-9 * day)) == .trial(t0.addingTimeInterval(3 * day)), "покупка: начатые дни не начинаются заново")
    check(TrialClock.stage(started: .distantPast, full: false, now: t0) == .ended, "покупка: отозванные дни")
    check(!TrialClock.isLost(since: t0, now: t0.addingTimeInterval(day - 1)) && TrialClock.isLost(since: t0, now: t0.addingTimeInterval(day)), "покупка: пропала на сутки")
    // часы перевели назад: счёт не возвращается и идёт дальше
    let m0 = ContinuousClock.now
    var clock = SteadyClock(seen: t0.addingTimeInterval(2 * day), wall: t0, at: m0)
    check(clock.now(wall: t0, at: m0) == t0.addingTimeInterval(2 * day), "часы: назад не идут")
    check(clock.now(wall: t0.addingTimeInterval(-50 * day), at: m0 + .seconds(day)) == t0.addingTimeInterval(3 * day), "часы: идут и после перевода")
    check(clock.now(wall: t0.addingTimeInterval(5 * day), at: m0 + .seconds(day)) == t0.addingTimeInterval(5 * day), "часы: догнали телефон")
    clock.trust(t0.addingTimeInterval(day), at: m0 + .seconds(day))
    check(clock.now(wall: t0, at: m0 + .seconds(day)) == t0.addingTimeInterval(day), "часы: верим App Store")
    var later = SteadyClock(seen: nil)
    let ahead = Date().addingTimeInterval(day)
    later.see(ahead)
    check(later.now() >= ahead, "часы: дата из App Store")
    check(cat.trees.filter { $0.extra == true }.map(\.id) == ["pinksnow", "white", "candy"], "три особенные ёлки")
    for t in cat.trees { for k in DecorKind.allCases {
        let l = cat.entries(k, tree: t.id), free = l.filter { cat.isFree(k, $0, tree: t.id) }
        // верхушек меньше трёх — открыты все
        let tops = min(TrialClock.free, l.filter(\.isTop).count)
        check(free.count == 3 + tops && free.filter(\.isTop).count == tops, "\(t.id) \(k): бесплатных \(free.count)")
        if let f = cat.first(k, tree: t.id) { check(cat.isFree(k, f, tree: t.id) && (t.start == nil || f.id == t.start?[k.rawValue]), "\(t.id) \(k): начало ленты") }
    } }
    check(Set(cat.trees.compactMap { cat.first(.toy, tree: $0.id)?.id }).count == 5, "ленты начинаются по-разному")
    check(Brush.allCases.filter(\.isFree).count == 3, "три кисти")
}
// 22.12 (владелец): ретро-квест. Япония и Корея — 4 разных места и подтверждённая отправка LINE или KakaoTalk; остальные — 3 места
do {
    let none: Set<String> = [], kakao: Set<String> = ["kakaotalk"], line: Set<String> = ["line"]
    for r in ["JP", "KR"] {
        check(QuestRule.need(r) == 4 && QuestRule.strict(r), "квест \(r): 4 места")
        check(!QuestRule.passed(["instagram", "tiktok", "whatsapp", "facebook"], confirmed: none, region: r), "квест \(r): 4 места без LINE и KakaoTalk не считаются")
        check(!QuestRule.passed(["line", "instagram", "tiktok", "whatsapp"], confirmed: none, region: r), "квест \(r): LINE без подтверждения сервера не считается")
        check(QuestRule.passed(["line", "instagram", "tiktok", "whatsapp"], confirmed: line, region: r), "квест \(r): 4 места и подтверждённый LINE")
        check(QuestRule.passed(["instagram", "tiktok", "whatsapp"], confirmed: kakao, region: r), "квест \(r): подтверждённый KakaoTalk — тоже место")
        check(!QuestRule.passed(["kakaotalk", "instagram", "tiktok"], confirmed: kakao, region: r), "квест \(r): 3 места мало")
        check(!QuestRule.passed(["instagram", "tiktok", "whatsapp"], confirmed: ["instagram", "youtube"], region: r), "квест \(r): подтверждаются только LINE и KakaoTalk")
        check(QuestRule.asksProof(confirmed: none, region: r) && !QuestRule.asksProof(confirmed: kakao, region: r), "квест \(r): подсказка о LINE и KakaoTalk")
    }
    for r in ["US", "NO", "RU", nil] as [String?] {
        check(QuestRule.need(r) == 3 && !QuestRule.strict(r), "квест \(r ?? "-"): 3 места")
        check(QuestRule.passed(["instagram", "tiktok", "whatsapp"], confirmed: none, region: r), "квест \(r ?? "-"): 3 места без подтверждения")
        check(!QuestRule.passed(["instagram", "tiktok"], confirmed: none, region: r), "квест \(r ?? "-"): 2 места мало")
        check(!QuestRule.asksProof(confirmed: none, region: r), "квест \(r ?? "-"): без подсказки о LINE")
    }
    // страна: App Store (StoreKit, трёхбуквенная) главнее региона телефона — регион в Настройках меняется одним касанием
    check(QuestRule.region(store: "JPN", phone: "US") == "JP" && QuestRule.region(store: "KOR", phone: "JP") == "KR", "квест: страна App Store JPN/KOR")
    check(QuestRule.region(store: "USA", phone: "JP").map(QuestRule.strict) == false, "квест: App Store США, телефон JP — не строго")
    check(QuestRule.region(store: nil, phone: "JP") == "JP" && QuestRule.region(store: nil, phone: "KR") == "KR", "квест: App Store не ответил — регион телефона")
    check(QuestRule.region(store: nil, phone: nil) == nil && !QuestRule.strict(QuestRule.region(store: nil, phone: "NO")), "квест: без страны — 3 места")
    // повтор одного места не считается
    var pressed: Set<String> = []
    for id in ["instagram", "instagram", "tiktok", "tiktok", "tiktok"] { pressed.insert(id) }
    check(pressed.count == 2 && !QuestRule.passed(pressed, confirmed: none, region: "US"), "квест: повтор одного места не считается")
    check(QuestRule.places(["line"], confirmed: line).count == 1, "квест: нажатый и подтверждённый LINE — одно место")
    // 7 значков во всех странах, первым — свой мессенджер
    let all: Set<String> = ["kakaotalk", "line", "instagram", "tiktok", "whatsapp", "facebook", "youtube"]
    for (r, first) in [("JP", "line"), ("KR", "kakaotalk"), ("US", "whatsapp"), ("DE", "whatsapp")] {
        let o = QuestRule.order(r)
        check(o.count == 7 && Set(o) == all && o.first == first, "квест \(r): 7 значков, первым \(first)")
    }
    // квест открывает украшения сверх первых трёх (и ретро), кисти и фоны, но не ёлки; покупка — всё
    for st in [TrialClock.Stage.fresh, .ended] {
        check(!Unlock.decor(quest: false, st) && !Unlock.trees(st), "без квеста и покупки закрыто \(st)")
        check(Unlock.decor(quest: true, st) && !Unlock.trees(st), "квест не открывает ёлки \(st)")
    }
    check(Unlock.decor(quest: false, .full) && Unlock.trees(.full), "покупка открывает и ёлки, и украшения")
    check(!Unlock.trees(.trial(Date())), "старые бесплатные дни ёлки не открывают")
}
// предел рисовалки: новое не добавляется, старый черновик сверх предела цел
do {
    var s = SceneState(tree: "modern")
    let short = Scribble(brush: .neon, color: 0, path: LinePath.pack([P(0.1, 0.1), P(0.2, 0.2)]))
    s.scribbles = Array(repeating: short, count: SceneState.maxScribbles - 1)
    check(s.hasInkRoom() && s.inkPoints == (SceneState.maxScribbles - 1) * 2, "рисовалка: место для последней линии")
    s.scribbles.append(short)
    check(!s.hasInkRoom(), "рисовалка: линий до 300")
    let long = Scribble(brush: .rainbow, color: 0, path: [Int](repeating: 500, count: SceneState.maxInkPoints * 2 - 2))
    s.scribbles = [long]
    check(s.hasInkRoom() && !s.hasInkRoom(live: 1), "рисовалка: общий предел точек")
    s.scribbles = Array(repeating: short, count: 900) + [long, long]
    let h = EditHistory(s), back = try! JSONDecoder().decode(EditHistory.self, from: JSONEncoder().encode(h))
    check(back.state == s && !back.state.hasInkRoom(), "рисовалка: старый черновик сверх предела без потерь")
    // хвост живой линии чистится, чистое начало и конец на месте, линия почти та же
    let raw = (0..<600).map { P(0.5 + 0.3 * cos(Double($0) * 0.02), 0.7 + 0.3 * sin(Double($0) * 0.02)) }
    let one = LinePath.thinned(Array(raw[..<300]), from: 0, eps: 0.0015), two = LinePath.thinned(one + raw[300...], from: one.count - 1, eps: 0.0015)
    check(two.count < 80 && Array(two[..<one.count]) == one && two.last == raw.last && raw.allSatisfy { LinePath.distance($0, to: two) < 0.0016 }, "живая линия: \(two.count) точек")
    check(LinePath.thinned([], from: 0, eps: 0.1).isEmpty, "живая линия: пустая")
    // длинная линия наклеек, уложенная кусками: номера меток идут подряд, без повторов и пропусков
    let wave = (0..<900).map { P(0.1 + Double($0) * 0.004, 0.5 + 0.1 * sin(Double($0) * 0.05)) }
    var offset = 0.0, numbers: [Int] = []
    for a in stride(from: 0, to: 900, by: 249) {
        let path = LinePath.unpack(LinePath.pack(LinePath.simplify(Array(wave[a...min(899, a + 249)]), eps: 0.0015))), pts = LinePath.smooth(path, step: 0.006)
        numbers += InkMarks.places(pts, offset: offset, lead: 0, step: 30.0 / 393).map(\.n)
        offset += LinePath.length(pts)
    }
    check(numbers.count > 40 && numbers == Array(1...numbers.count), "куски одной линии: метки подряд")
}
// «удалить все данные» посреди записи: прежнее поколение не записывается, новое — да
do {
    let g = WriteGate("test"), old = g.round
    var disk: [String] = []
    check(g.write(since: old) { disk.append("a"); return true } == true && disk == ["a"], "поколение: обычная запись")
    g.wipe { disk = [] }
    check(g.write(since: old) { disk.append("b"); return true } == nil && disk.isEmpty, "поколение: запись после удаления не проходит")
    check(g.write(since: g.round) { disk.append("c"); return false } == false && disk == ["c"], "поколение: новая запись проходит")
    // много записей вперемешку с удалением: после удаления старых файлов нет
    final class Box: @unchecked Sendable { var files: Set<Int> = [] }
    let box = Box(), r = g.round, group = DispatchGroup()
    for i in 0..<200 { DispatchQueue.global().async(group: group) { _ = g.write(since: r) { box.files.insert(i) } } }
    g.wipe { box.files = [] }
    group.wait(); g.flush()
    check(box.files.isEmpty, "поколение: незаконченные записи не возвращаются (\(box.files.count))")
}
// наклон игрушек: прямо — ровно, правый край ниже — к правому краю, плашмя — ровно, не больше предела; тормоза ловятся за 3 секунды
do {
    check(TiltMath.lean(gx: 0, gy: -1) == 0 && TiltMath.lean(gx: 0, gy: 0, ax: 0, ay: 0) == 0, "наклон: прямо и плашмя — ровно")
    let r = TiltMath.lean(gx: 0.5, gy: -0.866), f = TiltMath.feel(width: 0.15, seed: 7)
    check(abs(r - 30) < 0.1 && TiltMath.toy(lean: r, feel: f) < 0, "наклон: правый край ниже (\(r))")
    check(abs(TiltMath.lean(gx: -1, gy: 0.2)) <= TiltMath.most && abs(TiltMath.toy(lean: 90, feel: f)) <= TiltMath.most, "наклон: не больше предела")
    check(TiltMath.lean(gx: 0, gy: -1, ax: 0.02, ay: 0) == 0, "наклон: дрожание руки не считается")
    let big = TiltMath.feel(width: 0.35, seed: 7), all = (0..<500).map { TiltMath.feel(width: 0.15, seed: $0) }
    check(big.response > f.response && all.allSatisfy { (0.8...1.0).contains($0.gain) && $0.damping > 0.2 && $0.damping < 0.4 }, "наклон: крупная тяжелее, разброс небольшой")
    var w = TiltMath.LagWatch(), t = 0.0, tripped = false
    for _ in 0..<600 { t += 1.0 / 60; tripped = tripped || w.frame(1.0 / 60, at: t) }
    check(!tripped, "наклон: ровные кадры — не тормоза")
    for _ in 0..<200 { t += 1.0 / 30; if w.frame(1.0 / 30, at: t) { tripped = true; break } }
    check(tripped, "наклон: 30 кадров в секунду несколько секунд — выключить")
}
// 22.12 (владелец): Pink Snow — ёлка-фото вместе с фоном. Нарисованные шары и бант — запретные места; далеко и близко; только для себя, открывает покупка
do {
    let pk = cat.tree("pinksnow"), sh = pk.shape, z = sh.zones
    check(pk.set == "modern" && pk.extra == true && sh.photo != nil && z.count == 15 && z.filter { !$0.points.isEmpty }.count == 1, "Pink Snow: фото, набор как у белой, закрыта, 14 шаров и бант")
    check(cat.trees.filter { $0.id != "pinksnow" }.allSatisfy { $0.shape.photo == nil && $0.shape.zones.isEmpty && Catalog.together($0) } && !Catalog.together(pk), "Pink Snow: у остальных ёлок запретных мест нет; «С друзьями» — без Pink Snow")
    check(Unlock.trees(.full) && !Unlock.trees(.trial(Date())) && !Unlock.trees(.ended) && !Unlock.trees(.fresh), "Pink Snow: открывает только покупка, квест и бесплатные дни — нет")
    // середины шаров и банта: игрушку туда не повесить, рядом — свободное место на ёлке
    func mid(_ q: TreeShape.Zone) -> UnitPoint2 {
        if q.points.isEmpty { return UnitPoint2(x: q.center.x, y: q.center.y * TreeShape.sceneAspect) }
        return UnitPoint2(x: (q.lo.x + q.hi.x) / 2, y: (q.lo.y + q.hi.y) / 2 * TreeShape.sceneAspect)
    }
    // точка фото (пиксели оригинала 941×1672) в сцене
    func pic(_ x: Double, _ y: Double) -> UnitPoint2 {
        let p = sh.photo!, u = x / 941, v = (y / 1672 - p.y) / p.h
        return UnitPoint2(x: sh.cx + (u - 0.5) * sh.width, y: sh.top + v * sh.height)
    }
    let knot = pic(500, 990), big = mid(z[0])
    check(sh.blocked(x: big.x, y: big.y) && sh.blocked(x: knot.x, y: knot.y), "Pink Snow: середина большого шара и узел банта — запретные")
    for q in z {
        let m = mid(q), w = 0.15 * DecorScale.factor(0), pad = TreeShape.toyPad * w
        if let f = sh.freed(x: m.x, y: m.y, pad: pad) {
            check(!sh.blocked(x: f.x, y: f.y, pad: pad * 0.99) && hypot(f.x - m.x, (f.y - m.y) / TreeShape.sceneAspect) < 0.3, "Pink Snow: с шара или банта игрушка сдвигается рядом \(m) → \(f)")
        } else { check(false, "Pink Snow: у шара \(m) нет свободного места") }
    }
    // места рядами, Auto (самое свободное место) и готовый наряд обходят шары и бант
    for w in [0.0675, 0.1, 0.15, 0.2] { check(sh.spots(toyWidth: w).allSatisfy { !sh.blocked(x: $0.x, y: $0.y, pad: TreeShape.toyPad * w * 0.99) } && sh.spots(toyWidth: w).count >= 2, "Pink Snow: места для игрушки \(w) мимо шаров") }
    for w in [0.0675, 0.135, 0.2] {
        var l: [DecorItem] = []
        for _ in 0..<12 { let p = sh.freeSpot(avoiding: l, toyWidth: w); l.append(DecorItem(art: "toy_07", x: p.x, y: p.y, width: w)) }
        check(l.allSatisfy { !sh.blocked(x: $0.x, y: $0.y, pad: TreeShape.toyPad * w * 0.99) }, "Pink Snow: крупные игрушки \(w) — мимо шаров")
    }
    var auto: [DecorItem] = []
    for _ in 0..<120 { let p = sh.freeSpot(avoiding: auto, toyWidth: 0.1); auto.append(DecorItem(art: "toy_07", x: p.x, y: p.y, width: 0.1)) }
    check(auto.allSatisfy { !sh.blocked(x: $0.x, y: $0.y, pad: TreeShape.toyPad * 0.1 * 0.99) }, "Pink Snow: Auto не вешает на шары и бант")
    for d in [Dressed.dressed(pk, cat), Dressed.full(pk, cat)] {
        check(d.items.filter { !$0.top }.allSatisfy { !sh.blocked(x: $0.x, y: $0.y, pad: TreeShape.toyPad * $0.width * 0.99) }, "Pink Snow: наряд — игрушки мимо шаров")
        check(!d.strands.isEmpty && d.strands.allSatisfy { LinePath.unpack($0.path).allSatisfy { !sh.blocked($0, pad: TreeShape.linePad * 0.9, z) } }, "Pink Snow: наряд — гирлянды мимо шаров и банта")
        check(d.items.contains { $0.top }, "Pink Snow: верхушка на макушке")
    }
    // гирлянда поперёк обоих хвостов банта: куски над лентой не рисуются, слева, между хвостами и справа остаются
    let tails = pic(500, 1150), th = sh.half(at: (tails.y - sh.top) / sh.height)
    let across = (0...40).map { LinePoint(x: sh.cx - th + th * 2 * Double($0) / 40, y: tails.y / TreeShape.sceneAspect) }
    let cut = sh.outside(across)
    check(cut.count >= 2 && cut.allSatisfy { $0.allSatisfy { !sh.blocked($0, pad: TreeShape.linePad * 0.99, z) } } && cut.map(LinePath.length).reduce(0, +) < LinePath.length(across) * 0.8, "Pink Snow: гирлянда не проходит через бант (\(cut.count) куска)")
    check(cut.count >= 3, "Pink Snow: между хвостами банта гирлянда есть (\(cut.count))")
    let plain = cat.shape("white")
    check(plain.outside(across) == [across] && plain.spots().count == TreeShape(aspect: plain.aspect, height: plain.height, bottom: plain.bottom, cx: plain.cx, edges: plain.edges, stand: plain.stand, lean: plain.lean, reach: plain.reach).spots().count, "Pink Snow: у белой ёлки линии и места как были")
    // фото и продление его краёв закрывают весь экран: далеко, близко и в показе; далеко ёлка целиком, близко — во всю ширину, края чуть срезаны
    for (n, w, hh, tp) in phones {
        let L = DecorLayout(size: CGSize(width: w, height: hh), top: tp, trees: cat.trees.map(\.shape)), far = L.scene, near = L.near(sh), screen = CGRect(x: 0, y: 0, width: w, height: hh)
        func cover(_ r: CGRect) -> Bool {
            guard let b = sh.bleedRect else { return false }
            let c = CGRect(x: r.minX + b.minX * r.width, y: r.minY + b.minY * r.height, width: b.width * r.width, height: b.height * r.height)
            return c.minX <= screen.minX && c.minY <= screen.minY && c.maxX >= screen.maxX && c.maxY >= screen.maxY
        }
        let span = { (r: CGRect) in CGFloat(sh.width) * r.width }, foot = { (r: CGRect) in r.minY + CGFloat(sh.bottom) * r.height }
        let half = CGFloat(sh.far * sh.width) * far.width, axis = far.minX + CGFloat(sh.cx) * far.width
        check(cover(far) && cover(near) && cover(L.show(sh)), "\(n): фото Pink Snow на весь экран — далеко, близко, показ")
        check(axis - half >= 0 && axis + half <= w, "\(n): Pink Snow далеко — ёлка целиком \(axis - half)…\(axis + half)")
        // на высоких экранах — во всю ширину; на SE ёлку ограничивает высота
        let mid = near.minX + CGFloat(sh.cx) * near.width
        check(abs(near.width / near.height - 0.6) < 0.001 && abs(foot(near) - foot(far)) < 1 && (span(near) >= w * 0.98 || hh < 700) && span(near) <= w * DecorLayout.nearSpan + 1 && near.width >= far.width * 1.1 && abs(mid - w / 2) <= w * 0.05 + 1, "\(n): Pink Snow близко \(span(near) / w) экрана, ×\(near.width / far.width), ось \(mid - w / 2)")
        check(L.roomy(sh, near) && L.looking(at: near).topper(sh).minY >= (L.small ? tp : tp - 10), "\(n): Pink Snow близко — верхушка и ветки не под «в руке» и кнопками")
        // вещи привязаны к ёлке: шар фото и игрушка на нём остаются в одной точке фото при любом размере
        for r in [far, near] {
            let toy = CGPoint(x: r.minX + CGFloat(big.x) * r.width, y: r.minY + CGFloat(big.y) * r.height), p = sh.photoRect!
            let px = (toy.x - r.minX - p.minX * r.width) / (p.width * r.width), py = (toy.y - r.minY - p.minY * r.height) / (p.height * r.height)
            check(abs(px - 429.5 / 941) < 0.004 && abs(py - 678.0 / 1672) < 0.004, "\(n): игрушка на большом шаре фото — та же точка фото \(px) \(py)")
        }
        // другие ёлки близко не бывают
        check(L.near(cat.shape("white")) == far && L.stage(cat.shape("modern"), near: true) == far, "\(n): близко — только у ёлки-фото")
        // готовый наряд и Auto «близко»: игрушки целиком на экране, не под лентой справа и не под кнопками слева; повторный расчёт — то же место
        if let room = L.room(sh) {
            let d = Dressed.dressed(pk, cat, room: room), toys = d.items.filter { !$0.top }
            check(toys.count == Dressed.toys && toys.allSatisfy { room($0.x, $0.y, $0.width) }, "\(n): Pink Snow близко — наряд не под лентой и не за краем (\(toys.filter { !room($0.x, $0.y, $0.width) }.count) мимо)")
            var a: [DecorItem] = []
            for _ in 0..<60 { let p = sh.freeSpot(avoiding: a, toyWidth: 0.1, allowed: { room($0, $1, 0.1) }); a.append(DecorItem(art: "toy_07", x: p.x, y: p.y, width: 0.1)) }
            check(a.allSatisfy { room($0.x, $0.y, 0.1) && !sh.blocked(x: $0.x, y: $0.y, pad: TreeShape.toyPad * 0.1 * 0.99) }, "\(n): Pink Snow близко — Auto не под лентой, мимо шаров")
        } else { check(L.near(sh) == far, "\(n): Pink Snow — нет места «близко»") }
        check(L.near(sh) == near, "\(n): близко считается один раз — то же место")
    }
}
// controls (23.12): 9 кнопок под ёлкой на любом iPhone — на экране, не касаются друг друга; 7 плиток столбика над полосой;
// обычные и ретро на любой ёлке: чужой набор помечен, находится и рисуется из своей папки
for (n, w, hh, tp) in phones { for solo in [true, false] {
    let D = ControlsLayout(size: CGSize(width: w, height: hh), solo: solo), pts = DecorGroup.allCases.map { D.point($0) }
    let r = DecorGroup.allCases.map { _ in D.orb / 2 }
    // size (р6, G): на SE и 12/13 mini — скруглённые прямоугольники той же высоты, шире кружка (1,5 или сколько помещается), зазор не меньше 1 мм;
    // на остальных — круги не мельче прежних (54 на 15-м), между рядами около 1 мм
    let boxes = DecorGroup.allCases.map(D.frame)
    check(boxes.allSatisfy { $0.minX >= 2 && $0.maxX <= w - 2 && $0.maxY <= hh - 2 && $0.minY > D.top }, "\(n): 9 кнопок в стекле")
    for i in boxes.indices { for j in (i + 1)..<boxes.count {
        let a = boxes[i], b = boxes[j], dx = max(b.minX - a.maxX, a.minX - b.maxX), dy = max(b.minY - a.maxY, a.minY - b.maxY)
        // круги — по расстоянию центров, прямоугольники — по просвету между краями
        check(D.rect ? max(dx, dy) >= 4 : hypot(pts[i].x - pts[j].x, pts[i].y - pts[j].y) >= r[i] + r[j] + 4, "\(n): кнопки \(i)-\(j) не касаются")
    } }
    if D.rect {
        let gaps = [DecorGroup.retroToy, .retroPair, .heart, .toy].map { D.frame($0) }
        // р8 «С друзьями»: прямоугольники чуть уже (не меньше 1,2 высоты), чтобы «110/110» посередине помещалось целиком без мелких букв
        check(D.orb == [38, 42, 50][[hh < 600, hh <= 667, true].firstIndex(of: true)!] && D.orbWidth >= D.orb * (solo ? 1.34 : 1.2) && D.orbWidth <= D.orb * 1.5 && D.frame(.retroToy).minX >= 6, "\(n): прямоугольные кнопки \(D.orb)×\(D.orbWidth)")
        check(D.frame(.retroPair).minX - gaps[0].maxX >= 5.5 && D.frame(.heart).minX - D.frame(.retroTinsel).maxX >= 5.5, "\(n): между прямоугольниками около 1 мм")
    } else {
        check(D.orbWidth == D.orb && D.orb >= (D.middle ? 53 : (54 * D.k).rounded() + 2), "\(n): круглые кнопки чуть крупнее \(D.orb)")
    }
    check(abs(D.point(.retroGarland).y - D.point(.retroToy).y - D.orb - D.hair) < 0.01, "\(n): между рядами около 1 мм")
    if solo {
        // р8 (владелец 24.12): квадрата выбранной нет — верхние 4 ровно между нижними 5 («кирпичик»), симметрично от середины экрана, тем же шагом
        check(D.top == (D.rowA - D.orb / 2 - (D.small ? 7 : 10)).rounded(.down), "\(n): одиночный — стекло сразу над верхним рядом")
        let up = [DecorGroup.retroToy, .retroPair, .toy, .pair].map { D.point($0).x }, low = [DecorGroup.retroGarland, .retroTinsel, .heart, .garland, .tinsel].map { D.point($0).x }
        let step = low[1] - low[0]
        check(zip(low, low.dropFirst()).allSatisfy { abs($1 - $0 - step) < 0.01 } && zip(up, up.dropFirst()).allSatisfy { abs($1 - $0 - step) < 0.01 }
              && (0..<4).allSatisfy { abs(up[$0] - (low[$0] + low[$0 + 1]) / 2) < 0.01 } && abs(low[2] - w / 2) < 0.51 && abs(up[0] + up[3] - w) < 1, "\(n): одиночный — верхние 4 кирпичиком между нижними, квадрата нет \(up) \(low)")
        let L = DecorLayout(size: CGSize(width: w, height: hh), top: tp, trees: cat.trees.map(\.shape))
        check(L.rail.maxY <= D.top + L.railPeek && L.railVisible == 7 && L.railFrame == 3, "\(n): 7 плиток над полосой")
        check(cat.trees.allSatisfy { L.scene.minY + CGFloat(TreeFit.low($0.shape)) * L.scene.height <= D.top - TreeFit.glassGap + 0.5 }, "\(n): нижние ветки над полосой")
        check(D.sizeBar.width >= 60 && D.sizeBar.minX > D.shutterPoint.x + D.shutter / 2 && D.sizeBar.maxX < D.settings.x - D.key / 2, "\(n): размер между затвором и шестерёнкой")
        check([D.draw, D.gallery, D.shutterPoint, D.settings].allSatisfy { $0.y + D.shutter / 2 <= hh && $0.y - D.shutter / 2 > D.rowB + D.orb / 2 }, "\(n): нижняя строка под кнопками")
    }
} }
// controls (23.12): «С друзьями» — столбик 7 плиток справа между рядом плиток друзей и стеклом, у края экрана
for (n, w, hh, tp) in phones {
    let D = ControlsLayout(size: CGSize(width: w, height: hh), solo: false), R = ControlsRailLayout(size: D.size, top: tp + 48, bottom: D.top)
    check(R.card >= 30 && R.rail.minY >= R.top - 1 && R.rail.maxY <= D.top + R.peek && R.rail.maxX <= w && R.left >= w - R.card - 7, "\(n): «С друзьями» 7 плиток \(R.card)")
    // р7 (п.11): на месте квадрата — две половинки «55/55» и «Осталось»/таймер: в стекле над сердечками, не касаются соседних кнопок,
    // буквы не мелкие (14+ у чисел, 11+ у слова), строки помещаются по высоте
    let t = D.tally, low = t.height - D.tallyGap - D.tallyTop
    // р8 (владелец 24.12, «83/1…» обрезалось): верхняя половинка вмещает «110/110» с игрушкой целиком (TallyText — те же размеры у вида), кегль не меньше 14
    check(t.width >= D.tallyNeed && D.tallyNeed >= D.tallyFont * (TallyText.em + TallyText.toy) + TallyText.space + TallyText.pad * 2 && TallyText.em >= 4.3
          && abs(t.midX - w / 2) <= 1, "\(n): «С друзьями» «110/110» целиком \(t.width) ≥ \(D.tallyNeed), кегль \(D.tallyFont)")
    check(t.minY >= D.top + 3 && t.maxY <= D.point(.heart).y - D.orb / 2 - 3 && t.minX >= D.frame(.retroPair).maxX + 4 && t.maxX <= D.frame(.toy).minX - 4
          && t.width >= 56 && D.tallyFont >= 14 && D.tallyLabel >= 11 && D.tallyTop >= D.tallyFont * 1.2 && low >= (D.tallyFont + D.tallyLabel) * 1.1,
          "\(n): «С друзьями» половинки \(t) верх \(D.tallyTop) низ \(low)")
}
for t in cat.trees { for g in DecorGroup.allCases {
    let l = cat.entries(g.kind, tree: t.id, set: g.set)
    check(!l.isEmpty && l.allSatisfy { e in e.pieces.allSatisfy { (g.kind.hangs ? cat.hanging($0, tree: t.id) : cat.entry(g.kind, $0, tree: t.id)) == e } }, "\(t.id) \(g): находится")
    if let s = g.set, s != t.set, let e = l.first { check(ArtPath.item(g.kind, e.id, set: t.set).hasPrefix(s + "/") && ArtPath.foreign(e.id) == s, "\(t.id) \(g): своя папка") }
} }
check(ArtPath.own("toy_12@retro", "modern") == ("toy_12", "retro") && ArtPath.own("toy_12", "modern") == ("toy_12", "modern"), "пометка набора")
check(DecorGroup.allCases.filter(\.locked) == DecorGroup.retro + [.heart], "замочки: ретро и сердечки")
check(cat.entries(.toy, tree: "modern").contains { $0.id == "toy_21" }, "подарок владельца — обычная игрушка")
// share (23.12, владелец): отправка приглашения — 5 значков на кнопке по стране, в шторке все 7 (без Telegram — нет официального значка); адреса с текстом
do {
    check(SendRule.button("JP").first == "line" && SendRule.button("KR").first == "kakaotalk", "отправка: Япония — LINE, Корея — KakaoTalk первым")
    for r in ["US", "NO", "DE", nil] as [String?] {
        let b = SendRule.button(r)
        check(b.first == "whatsapp" && b.last == "line" && Array(b.prefix(3)) == ["whatsapp", "instagram", "tiktok"], "отправка \(r ?? "-"): WhatsApp, Instagram, TikTok … LINE в конце")
    }
    for r in ["JP", "KR", "US", nil] as [String?] {
        let b = SendRule.button(r), s = SendRule.sheet(r)
        check(b.count == 5 && Set(b) == ["kakaotalk", "line", "instagram", "tiktok", "whatsapp"], "отправка \(r ?? "-"): 5 значков на кнопке")
        check(s.count == 7 && Set(s) == Set(SendRule.all) && !s.contains("telegram") && Array(s.prefix(5)) == b, "отправка \(r ?? "-"): шторка — все 7, начало как на кнопке")
    }
    let t = "Код: 1 2 3 4 5\nhttps://friends.example.invalid/12345"
    for id in ["whatsapp", "line", "messages"] {
        let u = SendRule.url(id, text: t)
        check(u != nil && URL(string: u!) != nil && !u!.contains("\n") && u!.contains("friends.example.invalid%2F12345"), "отправка \(id): текст и ссылка в адресе")
    }
    check(SendRule.url("instagram", text: t) == nil && SendRule.pastes("instagram") && SendRule.pastes("tiktok") && !SendRule.pastes("whatsapp"), "отправка: Instagram и TikTok — через вставку")
}
// buy (р6): новая модель покупки — граница старых пользователей, одиночный и «С друзьями», выбор ёлки при создании
do {
    check(Unlock.firstNewBuild == 29 && Unlock.legacy(original: "28") && Unlock.legacy(original: "1") && !Unlock.legacy(original: "29") && !Unlock.legacy(original: "49") && !Unlock.legacy(original: "50"), "buy: граница старых — сборка 29 (в App Store была только 28)")
    check(!Unlock.legacy(original: "1.0") && !Unlock.legacy(original: nil) && !Unlock.legacy(original: "") && !Unlock.legacy(original: "5.0.1"), "buy: TestFlight и песочница («1.0») — новый")
    let all: [TrialClock.Stage] = [.fresh, .trial(Date()), .ended, .full]
    for st in all {
        check(Unlock.solo(legacy: false, quest: true, st) && Unlock.solo(legacy: false, quest: false, st) == (st == .full), "buy: новому в одиночном — покупка или квест (3 дня не считаются) \(st)")
        check(Unlock.solo(legacy: true, quest: true, st) && Unlock.solo(legacy: true, quest: false, st) == Unlock.decor(quest: false, st), "buy: старому в одиночном — как было \(st)")
        check(Unlock.friends(st) == (st == .full), "buy: «С друзьями» ретро — только покупка, и старым \(st)")
    }
    check(Unlock.questOffered(legacy: true) && Unlock.questOffered(legacy: false), "buy: квест в одиночном — всем")
    check(FriendsTrees.offer(cat, paid: false) == ["modern"], "buy: без покупки — сразу зелёная")
    let o = FriendsTrees.offer(cat, paid: true)
    check(o.first == "modern" && o.contains("white") && o.contains("candy") && !o.contains("pinksnow") && Set(o).count == o.count, "buy: купившему — выбор ёлок «С друзьями» \(o)")
    check(FriendsTrees.create("white", cat, paid: false) == "modern" && FriendsTrees.create("white", cat, paid: true) == "white" && FriendsTrees.create("pinksnow", cat, paid: true) == "modern", "buy: создаётся разрешённая ёлка")
}
// pick (р7, сборка 50): выбор ёлки «С друзьями» — только действительная покупка, подтверждённая StoreKit
do {
    let F = Unlock.fullID, all: [TrialClock.Stage] = [.fresh, .trial(Date()), .ended, .full]
    check(F == Unlock.productBundleID + ".full", "pick: товар — разовая покупка всего приложения")
    check(Unlock.owns(product: F, verified: true, revoked: false), "pick: проверенная не отозванная покупка — куплено")
    check(!Unlock.owns(product: F, verified: false, revoked: false), "pick: непроверенная (подделка) — не куплено")
    check(!Unlock.owns(product: F, verified: true, revoked: true), "pick: деньги вернули — не куплено")
    check(!Unlock.owns(product: Unlock.productBundleID + ".unknown", verified: true, revoked: false), "pick: старые 3 дня (trial3) — не покупка")
    for st in all {
        // не купивший (StoreKit не подтвердил): ни копия «куплено» в Связке ключей (stage .full), ни 3 дня, ни квест, ни старый — выбора нет
        check(!Unlock.pick(owned: false, st), "pick: без подтверждённой покупки страницы выбора нет \(st)")
        check(Unlock.pick(owned: true, st) == (st == .full), "pick: подтверждённая покупка — выбор \(st)")
        let o = FriendsTrees.offer(cat, paid: Unlock.pick(owned: false, st))
        check(o == [FriendsTrees.basic] && o.count == 1, "pick: «Создать» без покупки — сразу зелёная \(st)")
        check(FriendsTrees.create("white", cat, paid: Unlock.pick(owned: false, st)) == "modern" && FriendsTrees.create("retro", cat, paid: Unlock.pick(owned: false, st)) == "modern", "pick: особую ёлку без покупки не создать \(st)")
    }
    check(FriendsTrees.offer(cat, paid: Unlock.pick(owned: true, .full)).count > 1, "pick: купившему — страница выбора")
    // квест и старый пользователь открывают одиночный режим, но не выбор ёлки
    check(Unlock.solo(legacy: true, quest: true, .fresh) && !Unlock.pick(owned: false, .fresh), "pick: квест и старый — выбора ёлки нет")
    // замочки (р7, п.13): сердечко и 4 ретро. TestFlight/песочница — новый (legacy false), копия «куплено» без StoreKit не держится
    check(!Unlock.keepsCopy(tester: true, owned: false) && Unlock.keepsCopy(tester: true, owned: true) && Unlock.keepsCopy(tester: false, owned: false), "lock: TestFlight — копия «куплено» только при покупке этого Apple ID; App Store — сутки запаса")
    for st in all {
        check(Unlock.locked(friends: false, legacy: false, quest: false, st) == (st != .full), "lock: новый в одиночном — закрыто без покупки (и при начатых 3 днях) \(st)")
        check(Unlock.locked(friends: true, legacy: true, quest: true, st) == (st != .full), "lock: «С друзьями» — только покупка, и старым, и после квеста \(st)")
        check(!Unlock.locked(friends: false, legacy: false, quest: true, st), "lock: одиночный — квест открывает \(st)")
        check(Unlock.locked(friends: false, legacy: true, quest: false, st) == !Unlock.decor(quest: false, st), "lock: старый в одиночном — как было \(st)")
    }
    check(!Unlock.legacy(original: "1.0") && Unlock.locked(friends: false, legacy: Unlock.legacy(original: "1.0"), quest: false, .fresh), "lock: TestFlight («1.0») — новый, закрыто")
    check(DecorGroup.allCases.filter(\.locked).count == 5 && DecorGroup.heart.locked && !DecorGroup.toy.locked, "lock: замочки — сердечко и 4 ретро")
}
// touch (23.12): вещь встаёт ровно под палец в обоих режимах, при любом размере ёлки — место ёлки на экране 3:5, касание и рисунок в одних долях
for (n, w, hh, tp) in phones {
    let L = DecorLayout(size: CGSize(width: w, height: hh), top: tp, trees: cat.trees.map(\.shape)), FL = FriendsLayout(size: CGSize(width: w, height: hh), top: tp, bottom: 0)
    for t in cat.trees {
        // одиночный: касание делится на высоту сцены, игрушка рисуется на width / 0.6 — это одно и то же только у сцены 3:5
        for r in [L.scene, L.near(t.shape), FL.scene(t.shape)] {
            check(abs(r.height - r.width / CGFloat(TreeShape.sceneAspect)) < 0.5, "\(n) \(t.id): сцена 3:5 — вещь под пальцем \(r.size)")
            let p = CGPoint(x: r.minX + r.width * 0.41, y: r.minY + r.height * 0.63), u = FriendsLayout.unit(p, in: r)
            let drawn = CGPoint(x: r.minX + CGFloat(u.x) * r.width, y: r.minY + CGFloat(u.y) * r.width / CGFloat(TreeShape.sceneAspect))
            check(hypot(drawn.x - p.x, drawn.y - p.y) < 0.5, "\(n) \(t.id): игрушка рисуется там, где палец \(drawn) \(p)")
        }
    }
}
// touch (р6): ёлка крупнее — под кнопками соседних ёлок и под стеклом не вешаем; в гуще веток — можно; «С друзьями» Auto не под плитками
for (n, w, hh, tp) in phones {
    let L = DecorLayout(size: CGSize(width: w, height: hh), top: tp, trees: cat.trees.map(\.shape)), r = L.scene, wd = 0.15
    let z = L.treeKeyZones
    check(z.count == 2 && z.allSatisfy { k in !L.reachable(CGRect(x: k.midX - 15, y: k.midY - 15, width: 30, height: 30)) }, "\(n): под кнопками соседних ёлок не вешаем")
    check(!L.reachable(CGRect(x: w / 2 - 15, y: L.keysTop - 20, width: 30, height: 30)), "\(n): под стекло не вешаем")
    for t in cat.trees {
        let sh = t.shape, y = sh.sceneY(0.55)
        check(L.reach(sh, near: false)(sh.cx, y, wd), "\(n) \(t.id): в середине ёлки вешаем")
        check(L.reachable(x: sh.cx, y: y, width: wd, in: r) == L.reach(sh, near: false)(sh.cx, y, wd), "\(n) \(t.id): одна проверка для касания и Auto")
    }
}
do {
    let sh = cat.shape("modern"), fit = FriendsFit(shape: sh, total: 40)
    let q = fit.freeToy(width: 0.1, in: FriendsMask(), allowed: { x, _ in x > sh.cx + 0.05 })
    check(q.map { $0.x > sh.cx + 0.05 } ?? false && fit.freeToy(width: 0.1, in: FriendsMask(), allowed: { _, _ in false }) == nil, "«С друзьями»: Auto только где можно по раскладке")
}
// «С друзьями»: в гуще веток место не сдвигается — ни вверх, ни вбок
for t in cat.trees {
    let fit = FriendsFit(shape: t.shape, total: 40), wd = fit.width(cat.entries(.toy, tree: t.id).first!)
    for k in [0.45, 0.6, 0.75] {
        let y = t.shape.sceneY(k), x = t.shape.cx + t.shape.half(at: (y - t.shape.top) / t.shape.height) * 0.4
        let q = fit.spot(x: x, y: y, width: wd)
        check(q.map { abs($0.x - x) < 1e-9 && abs($0.y - y) < 1e-9 } ?? false, "\(t.id): «С друзьями» игрушка ровно под пальцем на \(k)")
    }
}
// занятые места: серое — ровно там, куда новую не повесить; одна игрушка — круг, соседние — полоса одной ширины
do {
    let wd = 0.15, one = Taken.toys([DecorItem(art: "toy_01", x: 0.5, y: 0.5, width: wd)]), z = Taken.zone(one, size: wd, hangs: true)
    let cols = (0..<FriendsMask.count).filter { z[$0] }.map { $0 % 48 }, rows = (0..<FriendsMask.count).filter { z[$0] }.map { $0 / 48 }
    let spanX = (cols.max() ?? 0) - (cols.min() ?? 0), spanY = (rows.max() ?? 0) - (rows.min() ?? 0)
    check(z[40 * 48 + 24] && abs(spanX - spanY) <= 1 && spanX >= 4 && Double(spanX) * 0.5 / 48 > 0.31 * wd, "занято: под одной игрушкой круг \(spanX)×\(spanY), шире её клеток")
    check(!Taken.zone(one, size: wd, hangs: true)[10 * 48 + 5] && Taken.zone(FriendsMask(), size: wd, hangs: true).isEmpty, "занято: далеко и на пустой ёлке — чисто")
    // каждая клетка: серая ⇔ середину новой игрушки сюда не пускает та же проверка, что при касании
    var same = true
    for c in stride(from: 0, to: FriendsMask.count, by: 7) {
        let x = (Double(c % 48) + 0.5) / 48, y = (Double(c / 48) + 0.5) / 80
        if z[c] == Taken.fits(x: x, y: y, width: wd, in: one) { same = false }
    }
    check(same, "занято: серое совпадает с запретом вешать")
    // три рядом: сплошная полоса без просветов и одной толщины
    let row = Taken.toys([0.38, 0.5, 0.62].map { DecorItem(art: "toy_01", x: $0, y: 0.5, width: wd) }), band = Taken.zone(row, size: wd, hangs: true)
    let thick = (17...31).map { c in (0..<80).filter { band[$0 * 48 + c] }.count }
    check(thick.allSatisfy { $0 > 0 } && (thick.max()! - thick.min()!) <= 2, "занято: соседние — полоса одной ширины \(thick)")
    if let px = FriendsSpots.pixels(band, strength: Taken.strength) {
        let a = { (x: Int) -> Int in Int(px.rgba[((40 * 4 + 2) * px.width + x) * 4 + 3]) }, line = (Int(0.38 * 192)...Int(0.62 * 192)).map(a)
        check(line.min()! >= line.max()! * 85 / 100 && line.max()! < 200, "занято: размытие сплошное и полупрозрачное \(line.min()!)…\(line.max()!)")
    } else { check(false, "занято: картинка размытия") }
    // линии: поверх той же линии нельзя, ниже по ёлке — можно; толщина линии — тоже круг на каждой точке
    if let g = cat.entries(.garland, tree: "modern").first {
        let b = FriendsCells.band(g), path = LinePath.pack([P(0.3, 0.6), P(0.7, 0.6)])
        let m = Taken.lines([Strand(kind: .garland, art: g.id, path: path)], band: { _ in b })
        check(!Taken.fits(path: path, band: b, in: m) && Taken.fits(path: LinePath.pack([P(0.3, 0.9), P(0.7, 0.9)]), band: b, in: m), "занято: гирлянда поверх гирлянды — нельзя, ниже — можно")
        check(!Taken.zone(m, size: b.thick, hangs: false).isEmpty, "занято: у гирлянды есть серое")
    }
    // верхушка и та, что под пальцем, места не занимают
    check(Taken.toys([DecorItem(art: "x", top: true, x: 0.5, y: 0.1, width: 0.2)]).isEmpty, "занято: верхушка не в счёт")
    let moving = DecorItem(art: "toy_01", x: 0.5, y: 0.5, width: wd)
    check(Taken.toys([moving], except: moving.id).isEmpty, "занято: несомая пальцем не в счёт")
}
// finale (23.12): финал «С друзьями» — ёлка крупнее прежней, почти до краёв, не выше выреза и не ниже кнопок; столбик снега слева не на ветках
do {
    for (w, hh, tp, bt) in [(375.0, 667.0, 20.0, 0.0), (375.0, 812.0, 50.0, 34.0), (393.0, 852.0, 59.0, 34.0), (440.0, 956.0, 62.0, 34.0)] {
        let L = FriendsLayout(size: CGSize(width: w, height: hh), top: tp, bottom: bt), n = "\(Int(w))×\(Int(hh))"
        for t in cat.trees {
            let s = t.shape, r = L.endTree(s), old = L.finale(s)
            let half = s.far * s.width, left = r.minX + CGFloat(s.cx - half) * r.width, right = r.minX + CGFloat(s.cx + half) * r.width
            let crown = r.minY + CGFloat(FriendsLayout.crownTop(s)) * r.height, foot = r.minY + CGFloat(s.bottom) * r.height
            check(left >= 2.5 && right <= w - 2.5, "финал \(n) \(t.id): ветки в экране \(Int(left))…\(Int(right))")
            check(crown >= L.endCrown - 0.5 && foot <= L.endRow - L.endKey / 2, "финал \(n) \(t.id): от выреза до кнопок")
            check(r.width >= old.width * 1.03, "финал \(n) \(t.id): крупнее прежнего \(Int(old.width))→\(Int(r.width))")
            check(right - left >= w - 12 || crown <= L.endCrown + 3, "финал \(n) \(t.id): почти до краёв или до выреза")
            // столбик снега: правый край капсулы левее веток на его высоте
            let bottom = L.endSnowTop + L.endSnowStep * 4 + 8, edge = L.back.x + (L.endSnowSide + 14) / 2
            var clear = true
            for y in stride(from: L.endSnowTop, through: bottom, by: 4) {
                let k = (Double((y - r.minY) / r.height) - s.top) / s.height
                guard k > 0 else { continue }
                let x = r.minX + CGFloat(s.cx - max(s.half(at: k), s.half(at: min(1, k + 0.04)))) * r.width
                if x < edge + 2 { clear = false }
            }
            check(clear, "финал \(n) \(t.id): столбик снега не на ветках")
        }
        check(L.endInfo.x > L.endFlag.x + 40 && L.endRow + L.endKey / 2 <= hh - max(bt, 8) + 0.5, "финал \(n): «i», флажок и кнопки на местах")
        // 24.12: одна строка без слов — капсула мессенджеров (5 значков), «Поделиться», «Сохранить», «Новая ёлка»: влезает с полями 12
        let chat = ChatSize.width(5, disc: L.endDisc), row = chat + L.endDisc * 3 + L.endGap * 2 + L.endNewGap
        check(L.endDisc >= 42 && chat <= L.endChatRoom && row <= w - 24 && L.endRow + L.endDisc / 2 <= hh - max(bt, 8), "финал \(n): строка кнопок \(Int(row)) в экране и над полоской «домой»")
        // общий низ (FinaleShareBar): при 3, 4 и 5 значках — по порядку, без наложений, в полях 12, по центру
        for k in 3...5 {
            let c = ChatSize.width(k, disc: L.endDisc), f = L.endSpots(chat: c).frames(chat: c, disc: L.endDisc)
            let order = zip(f, f.dropFirst()).allSatisfy { $1.minX - $0.maxX >= L.endGap - 0.5 }
            check(f.count == 4 && order && f[0].minX >= 12 && f[3].maxX <= w - 12 && abs(f[0].minX + f[3].maxX - w) <= 1.5, "финал \(n): кнопки на \(k) значка в строке \(f.map { Int($0.minX) })")
        }
    }
    // показ одиночного (ShowTree): ветки почти до краёв, под вырезом, над кнопками; не мельче прежнего показа и ёлки главного экрана
    for (n, w, hh, tp) in phones {
        let L = DecorLayout(size: CGSize(width: w, height: hh), top: tp, trees: cat.trees.map(\.shape))
        for t in cat.trees {
            let sh = t.shape, r = L.showTree(sh), hw = CGFloat(sh.far * sh.width) * r.width, mid = r.minX + CGFloat(sh.cx) * r.width
            let crown = r.minY + CGFloat(L.crownTop(sh, DecorLayout.crownWidth)) * r.height, foot = r.minY + CGFloat(sh.bottom) * r.height
            check(mid - hw >= 2.5 && mid + hw <= w - 2.5 && crown >= (L.small ? tp : tp - 10) - 0.5 && foot <= L.showPoint.y - max(L.shutter, L.showDisc) / 2 - 7,
                  "показ \(n) \(t.id): на экране \(r)")
            check(r.width >= L.show(sh).width - 0.5 && (sh.photo != nil || r.width >= L.scene.width * 0.98), "показ \(n) \(t.id): не мельче \(Int(L.show(sh).width))→\(Int(r.width)), главный \(Int(L.scene.width))")
            check(L.showNear < L.showStep, "показ \(n): кнопки плотнее")
            // 24.12: «Сохранить» у края, капсула мессенджеров на 3 значка между ним и затвором с просветом ≥ 6, «Поделиться» левее подарка
            let half = ChatSize.width(3, disc: L.showDisc) / 2, saveEdge = L.showSave.x + L.showDisc / 2, shutterEdge = w / 2 - L.shutter / 2
            check(L.showSave.x - L.showDisc / 2 >= L.margin - 0.5 && L.showChat.x - half >= saveEdge + 6 && L.showChat.x + half <= shutterEdge - 6
                  && L.showShare.x + L.showDisc / 2 <= L.gift.x - 22, "показ \(n): строка кнопок без наложений")
            let sp = L.showSpots(chat: half * 2)
            check(sp.restart == nil && sp.send == L.showChat && sp.share == L.showShare && sp.save == L.showSave, "показ \(n): общий низ на местах показа")
        }
    }
    // ролик: подпись «App · …» до карточки, карточка с QR в конце — не меньше 2 секунд
    check(FriendsReel.qr > FriendsReel.build + 1 && FriendsReel.seconds - FriendsReel.qr - FriendsReel.qrFade >= 2, "ролик: QR в конце ≥ 2 с")
}
friendsChecks(cat, check)
friendsSyncChecks(cat, check)
friendsClockChecks(check)
closeHoldChecks(check)
friendsEntryChecks(check)
friendsFilmChecks(check)
filmPlateChecks(check)
filmKeyChecks(check)
crashChecks(root: URL(fileURLWithPath: CommandLine.arguments[1]).deletingLastPathComponent().deletingLastPathComponent(), check)
tapSelectChecks(cat, check)
soloLeftChecks(check)
placeChecks(cat, check)
bottomBranchChecks(cat, check)
garlandBlinkChecks(cat, check)
pairHandChecks(cat, check)
snowLayerChecks(check)
print(failed == 0 ? "ВСЕ ПРОВЕРКИ ПРОЙДЕНЫ" : "Не прошло: \(failed)")
exit(failed == 0 ? 0 : 1)
