import Foundation

/// 24.12 (владелец): «красное нанёс, вторым не туда попал — попытка пропала; человек застревает, несколько кликов не может повесить».
/// Пара в руке: промах ничего не тратит, вторая половинка не теряется (одиночный — PairHand, «С друзьями» — FriendsPalette.back),
/// после 2 промахов подряд — стрелка к паре, после успеха её нет; обе висят — рука не пустеет
func pairHandChecks(_ cat: Catalog, _ check: (Bool, String) -> Void) {
    // одиночный: красное повесили, дальше промахи — в руке всё та же вторая половинка
    var p = PairHand()
    p.placed(of: 2)
    check(p.part == 1 && p.hung == [0], "пара: после первой в руке вторая")
    check(!p.missed() && p.part == 1, "пара: один промах — вторая на месте, стрелки ещё нет")
    check(p.missed() && p.part == 1 && PairHand.pointAfter == 2, "пара: 2 промаха подряд — стрелка, вторая всё ещё в руке")
    check(p.missed() && p.part == 1, "пара: третий промах — вторая не пропала")
    p.placed(of: 2)
    check(p.part == 0 && p.hung.isEmpty && p.misses == 0, "пара: обе висят — в руке снова первая, рука не пустеет, промахи сброшены")

    // коснулись уже повешенной половинки в руке — вторую это не сбрасывает
    var c = PairHand()
    c.placed(of: 2); c.choose(0)
    check(c.part == 0 && c.hung == [0], "пара: касание повешенной половинки не стирает, что она висит")
    c.placed(of: 2)
    check(c.part == 1, "пара: после неё — снова вторая, ничего не потеряно")

    // несли вторую пальцем, место не приняли — она снова в руке, попытка не потрачена
    var d = PairHand()
    d.placed(of: 2); d.missed()
    let before = d.lift(1, of: 2)
    check(d.part == 0 && d.hung.isEmpty, "пара: пока вторую несут, в руке следующая")
    d.drop(back: before)
    check(d.part == 1 && d.hung == [0] && d.misses == 1, "пара: не приняли — вторая снова в руке, счёт промахов прежний")
    check(d.missed(), "пара: и это промах подряд — стрелка")
    var e = PairHand()
    _ = e.lift(0, of: 2)
    check(e.part == 1 && e.hung == [0], "пара: приняли — повешено, в руке вторая")
    e.arm()
    check(e == PairHand(), "пара: другая карточка — заново с первой")

    // «С друзьями»: вторую половинку повесили, сервер не принял (занято) — в руке снова она, не первая
    if let pair = cat.entries(.pair, tree: "modern").first(where: { ($0.parts?.count ?? 0) == 2 }) {
        var pal = FriendsPalette()
        pal.fit(tree: "modern", limited: false, catalog: cat)
        pal.choose(.pair, pair, catalog: cat)
        let a = pal.pieces.first?.uid ?? ""
        let b = pal.renew(a) ?? ""
        check(pal.pieces.first?.art == pair.pieces[1], "друзья: после первой в руке вторая")
        let c2 = pal.renew(b) ?? ""
        check(pal.pieces.first?.art == pair.pieces[0] && !c2.isEmpty, "друзья: вторую повесили — в руке снова первая")
        check(pal.back(b) && pal.pieces.first?.art == pair.pieces[1] && pal.pieces.first?.uid != c2, "друзья: вторую не принял сервер — она снова в руке")
        check(!pal.back(b), "друзья: дважды не возвращается")
        pal.settled(a)
        check(!pal.back(a), "друзья: принятая сервером не возвращается")
        var one = FriendsPalette()
        one.fit(tree: "modern", limited: false, catalog: cat)
        if let toy = cat.entries(.toy, tree: "modern").first(where: { !$0.isTop }) {
            one.choose(.toy, toy, catalog: cat)
            let u = one.pieces.first?.uid ?? "", n = one.renew(u)
            check(!one.back(u) && one.pieces.first?.uid == n, "друзья: одиночная игрушка — рука не трогается")
        }
    } else { check(false, "в каталоге нет пары") }

    // код: промахи касания считаются, стрелка есть и гаснет, заглушек #selector нет
    func file(_ p: String) -> String { (try? String(contentsOfFile: p, encoding: .utf8)) ?? "" }
    let place = file("App/Main/SceneTouch+Place.swift"), toys = file("App/Editor/EditorModel+Toys.swift"), stage = file("App/Main/MainStage.swift"), send = file("App/Friends/Play/FriendsPlay+Send.swift")
    check(place.components(separatedBy: "model.missed()").count - 1 >= 4, "касание мимо считается промахом (4 места)")
    check(toys.contains("pointPair = false") && toys.contains("3_000_000_000") && toys.contains("pair.drop(back:"), "стрелка гаснет через 3 с, несомая половинка возвращается")
    check(stage.contains("PairPointer()") && file("App/Main/PairPointer.swift").contains("systemName: \"arrow.right\""), "стрелка к паре на экране")
    check(send.contains("palette.back(uid)") && send.contains("palette.settled(p.uid)"), "друзья: непринятая половинка возвращается в руку")
    check(!place.contains("Selector(\"x\")") && !toys.contains("Selector(\"x\")"), "без заглушек Selector(\"x\")")
}
