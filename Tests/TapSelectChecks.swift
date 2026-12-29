import Foundation

/// р7, п.17 (владелец, сборка 50): ретро-мишура «наносилась сама», когда её коснулись в столбике.
/// Касание плитки в столбике, квадрата выбранной или карточки полосы только ВЫБИРАЕТ; вешает только касание ёлки.
/// Оба режима (одиночный и «С друзьями»), любые украшения: игрушки, пары, гирлянды, мишура, сердечки, верхушка.
func tapSelectChecks(_ cat: Catalog, _ check: (Bool, String) -> Void) {
    // логика «С друзьями»: выбрали ретро-мишуру, коснулись ещё раз — выбор тот же, в руке та же карточка (не повешена, uid не сменился)
    if let tin = cat.entries(.tinsel, tree: "modern", set: "retro").first {
        var pal = FriendsPalette()
        pal.fit(tree: "modern", limited: false, catalog: cat)
        let first = pal.choose(.tinsel, tin, catalog: cat), uid = pal.pieces.first?.uid
        let again = pal.choose(.tinsel, tin, catalog: cat)
        check(first && !again && pal.pieces.count == 1 && pal.pieces.first?.uid == uid && pal.pieces.first?.kind == .tinsel,
              "п.17: ретро-мишура — второе касание не меняет выбор и ничего не вешает")
        var shut = FriendsPalette()
        shut.fit(tree: "modern", limited: true, catalog: cat)
        check(!shut.choose(.tinsel, tin, catalog: cat) && shut.pieces.isEmpty, "п.17: без покупки ретро-мишура не выбирается")
    } else { check(false, "п.17: в каталоге нет ретро-мишуры") }

    // код касаний: обработчики «коснулись в столбике / квадрата / карточки» не вешают ничего сами
    let hangs = ["hang(", "hangPicked", "freeLine(", "freeToy(", "freeSpot(", "crown(", "place(", "strandBegin(", "lineBegin(", "startCarry(", "outbox.add", "grab("]
    func file(_ p: String) -> String { (try? String(contentsOfFile: p, encoding: .utf8)) ?? "" }
    /// тело функции (от первой «{» после заголовка до парной «}»)
    func body(_ text: String, _ head: String) -> String? {
        guard let r = text.range(of: head), let open = text[r.upperBound...].firstIndex(of: "{") else { return nil }
        var depth = 0, i = open
        while i < text.endIndex {
            if text[i] == "{" { depth += 1 } else if text[i] == "}" { depth -= 1; if depth == 0 { return String(text[open...i]) } }
            i = text.index(after: i)
        }
        return nil
    }
    /// строка с меткой (замыкание в одну строку)
    func line(_ text: String, _ mark: String) -> String? { text.split(separator: "\n").first { $0.contains(mark) }.map(String.init) }
    func clean(_ s: String?) -> Bool {
        guard let s else { return false }
        let code = s.split(separator: "\n").map { l -> Substring in l.range(of: "//").map { l[..<$0.lowerBound] } ?? l }.joined(separator: "\n")
        return !hangs.contains { code.contains($0) }
    }
    let flow = file("App/Main/MainFlow.swift"), solo = file("App/Controls/SoloControls.swift"), scene = file("App/Main/SceneTouch.swift")
    let toys = file("App/Editor/EditorModel+Toys.swift"), touch = file("App/Friends/Play/FriendsPlay+Touch.swift")
    let play = file("App/Friends/Play/FriendsPlay.swift"), controls = file("App/Controls/FriendsControls.swift")
    let decorate = file("App/Friends/Play/FriendsDecorate.swift"), strip = file("App/Friends/Play/FriendsStrip.swift")
    check(!flow.isEmpty && !touch.isEmpty && !controls.isEmpty, "п.17: исходники касаний читаются")
    // одиночный: карточка в рамке, квадрат выбранной, игрушка «в руке» в углу
    check(clean(body(flow, "func tapped(_ e: Catalog.Entry)")) && clean(body(flow, "func hold(_ e: Catalog.Entry)")), "п.17 одиночный: касание карточки только выбирает")
    // р8 (владелец 24.12): квадрата выбранной в нижней панели нет (дублировал рамку столбика), столбика плиток ёлок слева вверху тоже нет —
    // ёлки листают только внизу (свайп под ёлкой и кнопки соседних ёлок)
    let deck = file("App/Controls/ControlsDeck.swift"), keys = file("App/Main/MainTopKeys.swift")
    check(!solo.contains("holdPicked") && !solo.contains("square:") && !deck.contains("PickedSquare") && !deck.contains("lo.square") && !deck.contains("showsSquare"), "р8 одиночный: квадрата выбранной нет")
    check(!keys.isEmpty && !keys.contains("TreeTiles") && !FileManager.default.fileExists(atPath: "App/Main/TreeTiles.swift") && keys.contains("key(-1)") && keys.contains("key(1)"), "р8 одиночный: плиток ёлок слева нет, ёлки листают внизу")
    check(clean(line(scene, "case .fresh(let e):")), "п.17 одиночный: касание украшения «в руке» только выбирает")
    check(!toys.contains("func hang("), "п.17 одиночный: «само на свободную ветку» убрано")
    // «С друзьями»: плитка в рамке, квадрат, кнопка, карточка полосы
    check(clean(body(controls, "private func act(")) && clean(body(controls, "private func open(_ g: DecorGroup)")) && clean(body(controls, "private func tell(")),
          "п.17 «С друзьями»: столбик, квадрат и кнопки только выбирают")
    check(clean(line(decorate, "again:")) && clean(line(decorate, "chose:")) && line(decorate, "again:")?.contains("askPlace") == true, "п.17 «С друзьями»: повторное касание — только подсказка")
    check(clean(body(touch, "func askPlace()")) && clean(body(play, "func choose(_ kind: DecorKind")) && clean(body(play, "func pick(_ uid: String)")), "п.17 «С друзьями»: выбор не вешает")
    check(clean(body(strip, "private func tap(_ p: FriendsPiece)")), "п.17 «С друзьями»: карточка полосы только выбирается")
    // верхушка из полосы потянута вверх — тоже только выбрана, садится касанием ёлки
    check(body(touch, "func grab(")?.contains("crown(") == false, "п.17 «С друзьями»: верхушка сама не садится")
}
